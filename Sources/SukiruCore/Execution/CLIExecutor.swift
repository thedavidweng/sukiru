import Foundation

/// Errors raised BEFORE any command of the batch runs.
public enum ExecutionError: Error, Equatable, Sendable {
    /// The batch was never reviewed — execution is refused with no
    /// snapshot, no subprocess, and no writes.
    case notReviewed(current: BatchStatus)
    case effectsNotApproved
    /// Another batch execution holds the cross-process lock
    /// (two batches never execute concurrently).
    case busy(lockPath: String)

    /// Human-readable refusal.
    public var message: String {
        switch self {
        case .effectsNotApproved:
            return
                "Explicit consent to plugin runtime or backend effects is required before execution"
        case .notReviewed(let current):
            return "refusing to execute: the batch is '\(current.rawValue)', not "
                + "'reviewed'; inspect every command and acknowledge the review first"
        case .busy(let lockPath):
            return "another batch execution is already in progress (execution lock: "
                + "\(lockPath)); wait for it to finish before starting a new batch"
        }
    }
}

/// Commands already ran and a record exists, but post-execution capture or
/// the semantic rescan failed.
public struct PostExecutionError: Error, LocalizedError {
    public let record: ExecutionRecord
    public let recordPath: String
    public let underlyingError: any Error

    public init(record: ExecutionRecord, underlyingError: any Error) {
        self.record = record
        recordPath = HostPathResolver.join(record.recordDirectory, "record.json")
        self.underlyingError = underlyingError
    }

    public var message: String {
        "Commands finished and execution record '\(record.batchID)' was persisted at "
            + "'\(recordPath)', but post-execution capture/rescan failed: "
            + String(describing: underlyingError)
    }

    public var errorDescription: String? { message }
}

/// The outcome of executing a reviewed batch: the batch with its final
/// terminal status and snapshot id, plus the full execution record.
public struct ExecutionResult: Equatable, Sendable {
    public let batch: CommandBatch
    public let record: ExecutionRecord

    public init(batch: CommandBatch, record: ExecutionRecord) {
        self.batch = batch
        self.record = record
    }
}

/// A batch command about to run, with the files its output is written to
/// while it runs.
public struct CommandStart: Equatable, Sendable {
    public let index: Int
    public let displayString: String
    public let stdoutFile: String
    public let stderrFile: String
}

/// The serialized subprocess runner for Command Batches.
///
/// Invariants enforced here:
/// - **Global serialization**: a process-wide gate plus a cross-process
///   mkdir lock — `npx`/`bunx` share one global install cache and race on
///   cold start.
/// - **Review gate**: only `reviewed` batches execute.
/// - **Snapshot before the first command**, always.
/// - **stdout/stderr to FILES, never pipes** (the 65 536-byte `npx --json`
///   pipe-truncation trap); stdin is `/dev/null` (no TTY).
/// - **Environment contract**: `CI=1`, `SKILLS_TELEMETRY=0`, `NO_COLOR=1`
///   (`CI` alone turns colors on in the skills CLI), `HOME` is
///   always the Sukiru-resolved home (= `SUKIRU_HOME` in sandboxes);
///   `GH_TOKEN` is stripped from every child and injected
///   only into gh (github-ledger) commands, never persisted;
///   `npm_config_prefer_offline=true` so `npx skills` runs the CLI already
///   on this Mac instead of silently updating it, and `npm_config_yes=true`
///   so a CLI not yet on this Mac is downloaded instead of prompting on a
///   stdin that cannot answer (see `SkillsCLI`).
/// - **Stop-on-first-failure** with per-command status, exit code, captured
///   output files, and duration.
/// - **Per-command timeout** terminating the child's whole process group.
/// - **Workspace boundary**: direct file operations (the ownerless-cleanup
///   exception) are preflighted against the batch's touched workspace roots
///   and refused out-of-bounds.
public struct CLIExecutor: Sendable {
    /// Default per-command timeout: far above the ~4.7 s cold `npx`
    /// resolution and realistic install times.
    public static let defaultCommandTimeout: TimeInterval = 600

    let environment: SukiruEnvironment
    let commandTimeout: TimeInterval
    /// PATH override for locating and spawning CLIs (validation shim
    /// directories); nil uses the live process PATH.
    let pathOverride: String?
    /// The GitHub token injected into gh commands only. The CLI/app wire in
    /// `ProcessInfo.processInfo.environment["GH_TOKEN"]`; it is never
    /// persisted anywhere by the executor.
    let ghToken: String?

    /// Serializes batch execution process-wide; the cross-process lock in
    /// `execute` extends the same guarantee across app/CLI instances.
    private static let processGate = NSLock()

    public init(
        environment: SukiruEnvironment,
        commandTimeout: TimeInterval = CLIExecutor.defaultCommandTimeout,
        pathOverride: String? = nil,
        ghToken: String? = nil
    ) {
        self.environment = environment
        self.commandTimeout = commandTimeout
        self.pathOverride = pathOverride
        self.ghToken = ghToken
    }

    /// `<home>/Library/Application Support/Sukiru/executions`.
    public func executionsRoot() -> String {
        HostPathResolver.join(
            environment.home, "Library/Application Support/Sukiru/executions")
    }

    /// Executes a reviewed batch: snapshot → serialized commands → record.
    ///
    /// `onCommandStart` is called on the executing thread just before each
    /// command runs.
    ///
    /// - Throws: `ExecutionError` for pre-command refusals (unreviewed,
    ///   lock held), or `SnapshotError` when the mandatory pre-execution
    ///   snapshot cannot be committed.
    @discardableResult
    public func execute(
        batch: CommandBatch, report: ScanReport, effectsApproved: Bool = false,
        onCommandStart: (@Sendable (CommandStart) -> Void)? = nil
    ) throws -> ExecutionResult {
        guard batch.status == .reviewed else {
            throw ExecutionError.notReviewed(current: batch.status)
        }
        guard !batch.requiresEffectsApproval || effectsApproved else {
            throw ExecutionError.effectsNotApproved
        }
        Self.processGate.lock()
        defer { Self.processGate.unlock() }
        let appSupport = HostPathResolver.join(
            environment.home, "Library/Application Support/Sukiru")
        let lock = ExecutionLock(path: HostPathResolver.join(appSupport, "execution.lock"))
        try lock.acquire()
        defer { lock.release() }
        // Runs before the lock is released, once this batch's record exists.
        defer { _ = try? HistoryRetention(environment: environment).pruneHoldingLock() }

        for condition in batch.commands.flatMap({ $0.hookPreconditions ?? [] }) {
            try condition.validate()
        }
        try HookExecutionPreflight.validate(batch, environment: environment)

        let recordDirectory = HostPathResolver.join(executionsRoot(), batch.id)
        try FileManager.default.createDirectory(
            atPath: recordDirectory, withIntermediateDirectories: true)

        // Snapshot BEFORE the first command runs — even when the first
        // command fails immediately, the snapshot and its ledger checksums
        // exist; capture is all-or-nothing.
        let store = SnapshotStore(environment: environment)
        let manifest = try store.capture(batch: batch, report: report)

        let affected = AffectedScope(workspaceIDs: batch.findingRefs.map(\.workspaceID))
        let fileRoots =
            RollbackFiles.roots(manifest: manifest, affected: affected, environment: environment)
            + batch.commands.flatMap { $0.captureRoots ?? [] }
        let snapshotDirectory = HostPathResolver.join(store.snapshotsRoot(), manifest.id)
        let beforeFiles = try RollbackFiles.capture(roots: fileRoots)
        try beforeFiles.write(to: snapshotDirectory, name: "before.json")

        let batchStart = Date()
        let execution = runCommands(
            batch.commands, bounds: workspaceBounds(batch: batch, report: report),
            recordDirectory: recordDirectory, onCommandStart: onCommandStart)

        let pending = try persistRecord(
            batch: batch, snapshotID: manifest.id, started: batchStart,
            outcome: ExecutionOutcome(
                commands: execution.records, diff: BatchDiff(entries: [], summary: []),
                affected: affected),
            recordDirectory: recordDirectory,
            fileEvidenceFailure: "Post-execution file evidence has not completed.")
        let record: ExecutionRecord
        do {
            record = try completePostExecution(
                pending: pending, before: beforeFiles, manifest: manifest, report: report,
                plannedOutcomes: execution.plannedOutcomes)
        } catch let error as PostExecutionError { throw error } catch {
            throw PostExecutionError(record: pending, underlyingError: error)
        }
        return executionResult(batch: batch, record: record)
    }

    /// Command outcomes stay persisted even when evidence or the rescan fails.
    private func completePostExecution(
        pending: ExecutionRecord, before: RollbackFiles, manifest: SnapshotManifest,
        report: ScanReport, plannedOutcomes: [String: PlannedFileOutcome]
    ) throws -> ExecutionRecord {
        let directory = HostPathResolver.join(
            SnapshotStore(environment: environment).snapshotsRoot(), manifest.id)
        let affected = AffectedScope(workspaceIDs: pending.affectedWorkspaceIDs)
        let after: RollbackFiles
        do {
            after = try RollbackFiles.capture(roots: before.roots)
            try after.write(to: directory, name: "after.json")
        } catch {
            let persisted = try pending.recordPostState(
                diff: pending.diff, fileEvidenceFailure: String(describing: error))
            throw PostExecutionError(record: persisted, underlyingError: error)
        }
        let fileDiff = PlannedFileOutcome.filtering(
            before.diff(to: after), after: after, outcomes: plannedOutcomes)
        _ = try pending.recordPostState(
            diff: fileDiff, scanFailure: "Post-execution scan has not completed.")
        let postReport: ScanReport
        let genericRoots: [String: String]
        do {
            genericRoots = try SnapshotStore.genericRoots(snapshotDirectory: directory)
            postReport = try ScanEngine(environment: environment).scan(affected.scanRequest)
        } catch {
            let persisted = try pending.recordPostState(
                diff: fileDiff, scanFailure: String(describing: error))
            throw PostExecutionError(record: persisted, underlyingError: error)
        }
        let diff = Differ(environment: environment).diff(
            touchedWorkspaceIDs: Set(affected.workspaceIDs),
            pre: report, post: postReport, manifest: manifest,
            capturedFileEntries: fileDiff.entries.filter { entry in
                genericRoots.keys.contains { entry.path == $0 || entry.path.hasPrefix($0 + "/") }
            })
        return try pending.recordPostState(diff: diff)
    }

    private func executionResult(batch: CommandBatch, record: ExecutionRecord) -> ExecutionResult {
        let finalBatch = CommandBatch(
            id: batch.id,
            createdAt: batch.createdAt,
            findingRefs: batch.findingRefs,
            decisions: batch.decisions,
            commands: batch.commands,
            snapshotID: record.snapshotID,
            status: record.batchStatus)
        return ExecutionResult(batch: finalBatch, record: record)
    }

    /// Runs every command in order, stopping on the first failure;
    /// unreached commands are recorded `.notRun`.
    private func runCommands(
        _ commands: [BatchCommand], bounds: [String], recordDirectory: String,
        onCommandStart: (@Sendable (CommandStart) -> Void)?
    ) -> (records: [CommandExecution], plannedOutcomes: [String: PlannedFileOutcome]) {
        let plannedByCommand = PlannedFileOutcome.outcomes(for: commands)
        let violations = preflightFileOperations(commands, bounds: bounds)
        var halted = false
        var records: [CommandExecution] = []
        for (index, command) in commands.enumerated() {
            if halted {
                records.append(Self.notRun(command, index: index))
                continue
            }
            let record: CommandExecution
            if let violation = violations[index] {
                record = Self.preflightFailure(command, index: index, kind: violation)
            } else {
                let files = outputFiles(index: index, recordDir: recordDirectory)
                onCommandStart?(
                    CommandStart(
                        index: index, displayString: command.displayString,
                        stdoutFile: files.stdout, stderrFile: files.stderr))
                record =
                    command.owningCLI == .file
                    ? runFileOperation(command, index: index, recordDir: recordDirectory)
                    : runCLICommand(command, index: index, recordDir: recordDirectory)
            }
            records.append(record)
            if record.status != .succeeded {
                halted = true
            }
        }
        return (
            records,
            PlannedFileOutcome.successful(plannedByCommand, records: records)
        )
    }

    /// Everything the post-run phase produces, bundled for the record.
    struct ExecutionOutcome {
        let commands: [CommandExecution]
        let diff: BatchDiff
        let affected: AffectedScope
    }

    /// Assembles the batch record and writes `record.json` atomically.
    private func persistRecord(
        batch: CommandBatch, snapshotID: String, started: Date,
        outcome: ExecutionOutcome, recordDirectory: String,
        fileEvidenceFailure: String? = nil, scanFailure: String? = nil
    ) throws -> ExecutionRecord {
        let ended = Date()
        let records = outcome.commands
        let status = terminalStatus(
            commands: records, fileEvidenceFailure: fileEvidenceFailure,
            scanFailure: scanFailure)
        let record = ExecutionRecord(
            batchID: batch.id,
            snapshotID: snapshotID,
            batchStatus: status,
            commandTimeoutSeconds: commandTimeout,
            startedAt: Self.timestamp(started),
            endedAt: Self.timestamp(ended),
            durationSeconds: Self.milliseconds(ended.timeIntervalSince(started)),
            recordDirectory: recordDirectory,
            commands: records,
            diff: outcome.diff,
            affectedRoots: outcome.affected.roots,
            affectedScope: outcome.affected.scope,
            affectedWorkspaceIDs: outcome.affected.workspaceIDs,
            fileEvidenceFailure: fileEvidenceFailure, scanFailure: scanFailure,
            unrestorableEffects: batch.requiresEffectsApproval
                ? batch.commands.filter {
                    $0.dangerFlags.contains(where: \.requiresEffectsApproval)
                }
                .compactMap(\.warning) : nil)
        let recordPath = HostPathResolver.join(recordDirectory, "record.json")
        try record.jsonData().write(to: URL(fileURLWithPath: recordPath), options: .atomic)
        return record
    }

    // MARK: - environment + PATH

    /// The child environment.
    func childEnvironment(for command: BatchCommand) -> [String: String] {
        var environment = ProcessInfo.processInfo.environment
        // GH_TOKEN is stripped from EVERY child and re-injected only into
        // gh (github-ledger) commands; the value is never written to disk.
        environment["GH_TOKEN"] = nil
        environment["CI"] = "1"
        environment["SKILLS_TELEMETRY"] = "0"
        environment["NO_COLOR"] = "1"
        if self.environment.homeIsOverridden {
            for key in SukiruEnvironment.externalEnvKeys { environment[key] = nil }
            for key in environment.keys where key.lowercased().hasPrefix("npm_config_") {
                environment[key] = nil
            }
            environment["TMPDIR"] = self.environment.home
        }
        if command.owningCLI == .vercel {
            environment["npm_config_prefer_offline"] = "true"
            environment["npm_config_yes"] = "true"
        }
        if !self.environment.home.isEmpty {
            environment["HOME"] = self.environment.home
        }
        if let pathOverride {
            environment["PATH"] = pathOverride
        }
        if command.owningCLI == .github, let ghToken, !ghToken.isEmpty {
            environment["GH_TOKEN"] = ghToken
        }
        if let workingDirectory = command.workingDirectory {
            environment["PWD"] = workingDirectory
        }
        return environment
    }

    /// Resolves an executable name against the effective PATH (absolute
    /// paths pass through). Returns nil when absent or not executable.
    func resolveExecutable(_ name: String) -> URL? {
        let fileManager = FileManager.default
        if name.contains("/") {
            return fileManager.isExecutableFile(atPath: name)
                ? URL(fileURLWithPath: name) : nil
        }
        let searchPath = pathOverride ?? ProcessInfo.processInfo.environment["PATH"] ?? ""
        for directory in searchPath.split(separator: ":") {
            let candidate = String(directory) + "/" + name
            if fileManager.isExecutableFile(atPath: candidate) {
                return URL(fileURLWithPath: candidate)
            }
        }
        return nil
    }
}
