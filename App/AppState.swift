import AppKit
import Foundation
import Observation
import SukiruCore

/// The app's single observable state object (views are
/// dumb — they render SukiruCore value types and dispatch user intents here).
///
/// Everything the surfaces show derives from two sources: the latest
/// `ScanReport` and the latest `CapabilityReport` (launch-time
/// probes). Both load asynchronously so the first frame never blocks on
/// subprocesses or disk walks. Selection and disclosure state live here so
/// they survive surface switches.
@MainActor
@Observable
final class AppState {
    /// A Health-surface focus set by the Library deep-link: show only
    /// the findings that implicate this skill in this scope.
    struct HealthFocus: Equatable {
        let skillName: String
        /// The ownership-bucket workspace id (`user` / `project:<root>`);
        /// findings carry this id or a host workspace nested under it.
        let scopeGroup: String
    }

    var surface: Surface = .library
    var libraryScope: LibraryScope = .all
    var pluginHost: PluginHost = .claude
    var selectedPluginIDs: Set<String> = []
    /// The Plugins tab shows the host's marketplace instead of its installations.
    var showsPluginMarketplace = false
    var selectedCatalogEntryID: String?
    /// Cursor's own marketplace list and official catalog, read on Refresh (ADR-0008).
    var cursorCatalog = CursorCatalogState()
    var pluginManagement = PluginManagementState()
    var hookState = HookNavigationState()
    private(set) var scanStatus: ScanStatus = .loading(lastOutcome: nil)
    private(set) var report: ScanReport? {
        didSet {
            reportRevision &+= 1
            derived.resetForReportChange()
        }
    }
    /// Host table ids of the agents installed on this Mac, as of the last scan.
    var detectedAgentIDs: Set<String> = []
    /// Bumps on every report change; keys the derived-state caches.
    private(set) var reportRevision = 0
    /// Health and lookup derivations, rebuilt only when their inputs change
    /// rather than on every render.
    let derived = DerivedStateCache()
    var skillDescriptions: [String: String] = [:]
    /// nil while the (async, background) capability probes are in flight.
    private(set) var capabilities: CapabilityReport?
    /// Runtime project-roots list. `SUKIRU_ROOTS` wins when set (the
    /// CLI-identical fixture path); otherwise the list the user built in
    /// Settings is restored from user defaults.
    private(set) var projectRoots: [String]
    /// True while a user-requested capability re-probe runs.
    var capabilityCheckRunning = false
    /// The installer CLI currently being installed or updated via Homebrew.
    var installerInFlight: InstallerTool?
    /// The tail of a failed Homebrew run, per tool, shown under its row.
    var installerFailures: [InstallerTool: String] = [:]
    /// Node.js version managers found on this Mac, in display priority.
    var nodeManagers: [NodeVersionManager] = []
    /// Where each installer CLI resolves on PATH, as of the last check.
    var installedPaths: [InstallerTool: String] = [:]
    /// The skills CLI's latest registry release, once the update check
    /// answers; nil when unknown (offline, or the CLI is not downloaded).
    var skillsLatestVersion: String?
    /// True while the user-requested skills CLI download/update runs.
    var skillsFetchInFlight = false
    /// The tail of a failed skills CLI download, shown under its row.
    var skillsFetchFailure: String?
    /// Selected Library skills (identity via `Self.skillID`), surviving surface switches.
    var selectedSkillIDs: Set<String> = []
    /// Expanded finding rows in Health, surviving surface switches.
    var expandedFindings: Set<String> = []
    /// Active Health skill focus (Library deep-link), nil = unfiltered.
    var healthFocus: HealthFocus?
    /// Active Health workspace filter: a workspace id from
    /// the report (`user`, `host:<id>`…), nil = all.
    var healthWorkspaceFilter: String?
    /// Selected finding row in Health (stable id via `Self.findingID`); the
    /// keyboard reveal/evidence menus act on it.
    var selectedFindingIDs: Set<String> = []
    var scanIsRunning: Bool { scanStatus.isRunning }

    // MARK: - Repair / Command Batch state

    /// The repair interaction in progress (decision, arbitration, adoption).
    var repairInteraction: RepairInteraction = .none
    /// The proposed batch awaiting confirmation; nil when none is on the table.
    var pendingBatch: CommandBatch?
    var effectsApprovedBatchID: String?
    /// The single confirmation every batch needs to run (ADR-0007) is up.
    var showingBatchConfirm = false
    /// Repairs a Fix All could not include, with the reason for each.
    var fixSkipped: [String] = []
    /// Repairs queued from Health, checked out together as one batch.
    var cart: [CartItem] = []
    /// Library updates, uninstalls, and host removals, checked out with the cart.
    var lifecycleQueue: [LifecycleRequest] = []
    var hostRemovalQueue: [HostRemovalRequest] = []
    var updateCheck = UpdateCheckState()
    /// The Library sheet currently collecting input.
    var librarySheet: LibrarySheet?
    /// Each orphan's source lookup (by `skillID`) for its row and sheet.
    var sourceLookups: [String: SourceLookup] = [:]
    /// Batch-construction refusal text (stale finding, ownership rule), shown
    /// inline. Core diagnostic text, English by design, like CLI stderr.
    var repairError: String?
    /// A capability-blocked repair attempt: a localized inline hint, apart
    /// from `repairError` so the copy flows through the string catalog.
    var repairBlockNotice: RepairBlock?
    /// True while a batch execution OR a rollback is in flight. Gates
    /// Execute and every rollback affordance (no rollback
    /// mid-execution; executions are globally serialized).
    var batchMutationInFlight = false
    /// The most recent in-app execution (succeeded or failed) — the result
    /// banner on Pending Changes.
    var lastExecutionRecord: ExecutionRecord?
    /// A pre-command execution refusal (lock busy, snapshot failure).
    var lastExecutionFailure: String?
    let batchOutput = BatchOutputLog()
    /// Snapshots history rows (batch executions + rollback events) from the
    /// on-disk records — persisted across relaunches.
    var historyRows: [HistoryRow] = []
    /// Selected history row in Snapshots (drives the diff pane + rollback cmd).
    var selectedHistoryID: String?
    /// The batch whose rollback, and the batches whose deletion, await
    /// confirmation.
    var historyPendingRollback: String?
    var historyPendingDeletion: Set<String> = []
    /// Rollback refusal/error text, surfaced on the Snapshots surface.
    var rollbackReview: RollbackPreview?
    var rollbackError: String?

    // MARK: - Search / Install state

    /// The query being run, the optional GitHub owner it is limited to, and
    /// the active backend: the skills.sh API (network read) or
    /// `gh skill search` (needs gh ≥ 2.90).
    var searchQuery = ""
    var searchOwnerTokens: [SearchOwnerToken] = []
    var searchBackend: SkillSearchResult.Backend = .skillsDotSh
    /// Search lifecycle, selected row, and its fetched skill preview.
    var searchPhase: SearchPhase = .idle
    var selectedSearchResultIDs: Set<String> = []
    var searchPreviewPhase: SearchPreviewPhase = .idle
    /// Install sheet presentation, installer choice (Vercel
    /// default — broader coverage) and target scope.
    var showingInstallSheet = false
    var installInstaller: InstallerChoice = .vercel
    var installTarget: InstallTarget = .user
    /// gh-ledger install host (--agent, from the common host set) and --pin.
    var ghInstallAgent = "codex"
    var ghPinRef = ""
    /// Vercel install hosts (`-a`; empty keeps the CLI's default), offered
    /// from the hosts detected when the sheet opened.
    var vercelInstallAgents: Set<String> = []
    var vercelInstallAgentOptions: [HostSpec] = []
    /// What the sheet installs, and the typed-repository flow's state.
    var installOrigin: InstallOrigin = .searchResult
    var repositoryInstall = RepositoryInstall()
    /// Install-batch build refusal (stale source, malformed repo).
    var installError: String?

    /// The launch environment (SUKIRU_HOME / SUKIRU_ROOTS / XDG overrides),
    /// identical wiring to the CLI. Read-only; root edits via
    /// `projectRoots`.
    let environment: SukiruEnvironment
    private let capabilityCache: CapabilityCache
    static let projectRootsDefaultsKey = "projectRoots"

    init() {
        Self.includeHomebrewInPath()
        let environment = SukiruEnvironment(reader: ProcessEnvironmentReader())
        self.environment = environment
        self.projectRoots =
            !environment.homeIsOverridden && environment.projectRoots.isEmpty
            ? UserDefaults.standard.stringArray(forKey: Self.projectRootsDefaultsKey) ?? []
            : environment.projectRoots
        self.capabilityCache = CapabilityCache(
            detector: CapabilityDetector(environment: environment))
    }

    /// Kicks off the launch sequence: fatal-environment pre-check (cheap
    /// synchronous `exists`), then the initial scan and the capability probes
    /// — both asynchronous, so the first frame renders immediately.
    @ObservationIgnored private var started = false

    func start() {
        guard !started else { return }
        started = true
        rescan()
        detectCapabilities()
        // Batch history is on-disk state, not a cache: it must be present at
        // launch and survive relaunches.
        loadHistory()
        pruneHistoryOnLaunch()
    }

    /// Re-runs the scan against the current environment and project roots.
    /// The previous report stays on screen while the scan runs (no flicker);
    /// surfaces swap when the new report lands. Used by the initial load,
    /// explicit Refresh (toolbar, Settings control, and ⌘R) and root
    /// add/remove — a health check IS a scan.
    ///
    /// A generation counter keeps overlapping runs coherent (only the latest
    /// run's completion applies), and the running flag is held for a minimum
    /// visible duration (0.6 s) so the non-reentrant run state
    /// is observable even on millisecond-fast fixture scans.
    func rescan() {
        let environment = Self.makeEnvironment(roots: projectRoots)
        let engine = ScanEngine(environment: environment)
        let request = ScanRequest()
        scanGeneration += 1
        let generation = scanGeneration
        let detection = startAgentDetection()
        let startedAt = ContinuousClock.now
        scanStatus = .loading(lastOutcome: scanStatus.outcome)
        Task.detached(priority: .userInitiated) { [weak self] in
            do {
                let report = try engine.scan(request)
                await self?.detectInstalledAgents(in: environment, detection)
                await self?.applyScanResult(
                    .success(report), generation: generation, startedAt: startedAt)
            } catch {
                await self?.applyScanResult(
                    .failure(error), generation: generation, startedAt: startedAt)
            }
        }
    }

    /// Monotonic counters identifying the latest requested scan, search and
    /// agent detection; stale completions are dropped instead of clobbering newer state.
    @ObservationIgnored var scanGeneration = 0
    @ObservationIgnored var searchGeneration = 0
    @ObservationIgnored var searchPreviewGeneration = 0
    @ObservationIgnored var searchDebounceTask: Task<Void, Never>?
    @ObservationIgnored var agentDetectionGeneration = 0
    /// Minimum time the running state stays visible once a scan starts.
    private static let minimumRunVisibility: Duration = .milliseconds(600)

    /// Applies a finished scan on the main actor; stale generations (a
    /// newer rescan was requested meanwhile) are ignored entirely.
    private func applyScanResult(
        _ result: Result<ScanReport, any Error>,
        generation: Int,
        startedAt: ContinuousClock.Instant
    ) async {
        guard generation == scanGeneration else { return }
        let outcome: ScanOutcome
        switch result {
        case .success(let report):
            self.report = report
            outcome = .loaded
            self.pruneSelection(using: report)
            loadSkillDescriptions(for: report, generation: generation)
        case .failure(let error):
            if let problem = error as? FatalEnvironmentProblem {
                switch problem {
                case .sukiruHomeMissing(let path):
                    self.report = nil
                    self.detectedAgentIDs = []
                    outcome = .homeMissing(path)
                }
            } else {
                outcome = .failed(UserFacingError.message(for: error))
            }
        }
        scanStatus = .loading(lastOutcome: outcome)
        let elapsed = startedAt.duration(to: .now)
        if elapsed < Self.minimumRunVisibility {
            try? await Task.sleep(for: Self.minimumRunVisibility - elapsed)
        }
        guard generation == scanGeneration else { return }
        scanStatus = .settled(outcome)
    }

    /// Runs the capability probes off the main actor via the shared cache
    /// (never block launch); repeat calls reuse it.
    func detectCapabilities() {
        let cache = capabilityCache
        Task.detached(priority: .utility) { [weak self] in
            await self?.adoptUserToolPath()
            let report = cache.current()
            await MainActor.run { self?.applyCapabilities(report) }
        }
    }

    /// Publishes a probe result, then asks the registry for the latest
    /// skills CLI: the update hint when one is on this Mac, otherwise the
    /// version a first `npx skills` command would download.
    private func applyCapabilities(_ report: CapabilityReport) {
        capabilities = report
        skillsLatestVersion = nil
        if report.npx.canRunSkills {
            checkForSkillsUpdate()
        }
    }

    /// Re-probes both CLIs, bypassing the launch-time cache.
    func recheckCapabilities() {
        guard !capabilityCheckRunning else { return }
        capabilityCheckRunning = true
        let cache = capabilityCache
        Task.detached(priority: .userInitiated) { [weak self] in
            await self?.adoptUserToolPath()
            let report = cache.refresh()
            await MainActor.run {
                self?.applyCapabilities(report)
                self?.capabilityCheckRunning = false
            }
        }
    }

    /// Adds a project root and rescans so every surface updates.
    func addProjectRoot(_ path: String) {
        guard !path.isEmpty, !projectRoots.contains(path) else { return }
        projectRoots.append(path)
        projectRoots.sort()
        saveProjectRoots()
        rescan()
    }

    /// Explicit roots or a fixture home must not overwrite saved user folders.
    private func saveProjectRoots() {
        guard !environment.homeIsOverridden, environment.projectRoots.isEmpty else { return }
        UserDefaults.standard.set(projectRoots, forKey: Self.projectRootsDefaultsKey)
    }

    /// Removes a project root and rescans.
    func removeProjectRoot(_ path: String) {
        projectRoots.removeAll { $0 == path }
        if libraryScope == .project(path) {
            libraryScope = .all
            selectedSkillIDs = []
        }
        saveProjectRoots()
        rescan()
    }

    /// Drops selection and focus state that no longer resolves after a rescan.
    private func pruneSelection(using report: ScanReport) {
        selectedSkillIDs.formIntersection(report.skills.map(Self.skillID))
        if let focus = healthFocus {
            let focusAlive = report.skills.contains { skill in
                skill.name == focus.skillName && scopeGroup(for: skill) == focus.scopeGroup
            }
            if !focusAlive {
                healthFocus = nil
            }
        }
        let live = Set(
            report.findings.indices.map { Self.findingID(report.findings[$0], index: $0) })
        expandedFindings = expandedFindings.intersection(live)
        selectedFindingIDs.formIntersection(live)
        if let filter = healthWorkspaceFilter {
            let workspaceAlive = report.workspaces.contains { $0.id == filter }
            if !workspaceAlive {
                healthWorkspaceFilter = nil
            }
        }
        // A repair draft mints its finding ID from the report it was opened
        // against; after a rescan (external Refresh or post-mutation) the ID
        // space changes, so a stale draft is dropped instead of risking a
        // stale-reference batch.
        let draftIsStale = repairDraft.map { draft in
            !FindingID.assignments(for: report.findings).contains { $0.id == draft.findingID }
        }
        if draftIsStale == true {
            repairInteraction = .none
        }
        pruneCart(using: report)
    }
}
