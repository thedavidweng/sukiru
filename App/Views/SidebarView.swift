import SukiruCore
import SwiftUI

/// The system sidebar presents the library and Sukiru's own tools first, then
/// the user's projects, then one expandable row per agent holding its skills,
/// plugins, hooks, extensions, and MCP servers. One destination is selected
/// at a time.
struct SidebarView: View {
    @Environment(AppState.self) private var state
    @AppStorage(SidebarArrangement.projectsKey) private var projects = SidebarArrangement.standard
    @AppStorage(SidebarArrangement.agentsKey) private var agents = SidebarArrangement.standard
    /// Agent ids, comma-separated; installed agents start expanded.
    @SceneStorage("sidebarCollapsedAgents") private var collapsedAgents = ""
    /// Agent ids, comma-separated; agents that are not installed start collapsed.
    @SceneStorage("sidebarExpandedLeftoverAgents") private var expandedLeftoverAgents = ""
    @SceneStorage("sidebarShowsNotInstalled") private var showsNotInstalled = true
    @Environment(\.openSettings) private var openSettings

    private enum Destination: Hashable {
        case surface(AppState.Surface)
        case userLibrary
        case project(String)
        case agentSkills(SidebarAgent)
        case plugins(PluginHost)
        case hooks(HookHost)
        case extensions(ExtensionHost)
        case mcpServers(ExtensionHost)
    }

    private var selection: Binding<Destination?> {
        Binding(
            get: {
                if state.surface == .plugins { return .plugins(state.pluginHost) }
                if state.surface == .hooks { return .hooks(state.hookState.host) }
                if state.surface == .extensions {
                    let host = state.hookState.extensionHost
                    return state.hookState.showsMCP ? .mcpServers(host) : .extensions(host)
                }
                guard state.surface == .library else { return .surface(state.surface) }
                switch state.libraryScope {
                case .all: return .surface(.library)
                case .user: return .userLibrary
                case .project(let root): return .project(root)
                case .agent(let agent): return .agentSkills(agent)
                }
            },
            set: { destination in
                guard let destination else { return }
                switch destination {
                case .surface(let surface):
                    state.surface = surface
                    if surface == .library {
                        state.libraryScope = .all
                    }
                case .userLibrary:
                    showLibrary(.user)
                case .project(let root):
                    showLibrary(.project(root))
                case .agentSkills(let agent):
                    showLibrary(.agent(agent))
                case .plugins(let host):
                    if state.pluginHost != host {
                        state.pluginHost = host
                        state.selectedPluginIDs = []
                        state.selectedCatalogEntryID = nil
                    }
                    state.surface = .plugins
                case .hooks(let host):
                    state.hookState.host = host
                    state.hookState.selectedID = nil
                    state.surface = .hooks
                case .extensions(let host), .mcpServers(let host):
                    state.hookState.extensionHost = host
                    state.hookState.showsMCP = destination == .mcpServers(host)
                    state.hookState.selectedExtensionID = nil
                    state.surface = .extensions
                }
            })
    }

    var body: some View {
        let shownAgents = agents.shown(SidebarAgent.all, available: state.isAvailable)
        let installedAgents = shownAgents.filter(state.isInstalled)
        let leftoverAgents = shownAgents.filter { !state.isInstalled($0) }
        let counts = state.agentIndex.counts
        List(selection: selection) {
            Section("Library") {
                row("All Skills", surface: .library, icon: "square.stack")
                    .badge(counts.all)
                    .tag(Destination.surface(.library))
                HStack(spacing: 0) {
                    AXToken(token: "sukiru.sidebar.userLibrary")
                    Label("User Library", systemImage: "person.crop.circle")
                }
                .badge(counts.user)
                .help("Show user-scope library items")
                .tag(Destination.userLibrary)
                row("MCP Servers", surface: .mcpServers, icon: "server.rack")
                    .badge(state.mcpServerCount)
                    .help("Inspect and switch MCP servers across every agent")
                    .tag(Destination.surface(.mcpServers))
            }
            Section("Tools") {
                row("Health", surface: .health, icon: "stethoscope")
                    .badge(
                        state.attentionFindingCount
                            + (state.report?.pluginInventory?.healthFindings.count ?? 0)
                            + state.hookProblemCount
                    )
                    .tag(Destination.surface(.health))
                row("Pending Changes", surface: .pending, icon: "list.bullet.rectangle")
                    .badge(state.queuedChangeCount)
                    .tag(Destination.surface(.pending))
                row("Snapshots", surface: .snapshots, icon: "camera.on.rectangle")
                    .tag(Destination.surface(.snapshots))
                row("Discover", surface: .search, icon: "safari")
                    .tag(Destination.surface(.search))
            }
            if !shownProjects.isEmpty {
                Section("Projects") {
                    ForEach(shownProjects, id: \.self) { root in
                        projectRow(root)
                            .badge(counts.projects[root, default: 0])
                            .tag(Destination.project(root))
                    }
                }
            }
            if !installedAgents.isEmpty {
                Section("Agents") {
                    agentRows(installedAgents, counts: counts)
                }
            }
            if !leftoverAgents.isEmpty {
                Section(isExpanded: $showsNotInstalled) {
                    agentRows(leftoverAgents, counts: counts)
                } header: {
                    Text("Not Installed")
                        .help(
                            "Agents not on this Mac that still leave skills, plugins, or hooks behind"
                        )
                }
            }
        }
        .listStyle(.sidebar)
        .onChange(of: state.projectRoots) { _, roots in
            // Fixture homes and explicit roots never rewrite the user's saved folders.
            if !state.environment.homeIsOverridden && state.environment.projectRoots.isEmpty {
                projects.retain(roots)
            }
        }
        .onChange(of: projects) { _, arrangement in
            if case .project(let root) = state.libraryScope, !arrangement.isShown(root) {
                state.libraryScope = .all
                state.selectedSkillIDs = []
            }
        }
        .onChange(of: agents) { _, arrangement in
            guard let agent = state.openAgent,
                !arrangement.isShown(agent, available: state.isAvailable(agent))
            else { return }
            state.selectedPluginIDs = []
            state.hookState.selectedID = nil
            state.hookState.selectedExtensionID = nil
            state.selectedSkillIDs = []
            state.libraryScope = .all
            state.surface = .library
        }
        .sidebarFooter {
            Button {
                state.addProjectRootViaPanel()
            } label: {
                Label("Add Project…", systemImage: "plus.circle")
            }
            .buttonStyle(.borderless)
            .help("Add a project folder whose skills Sukiru should read")
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }
}

extension SidebarView {
    private func row(
        _ title: LocalizedStringKey, surface: AppState.Surface, icon: String
    ) -> some View {
        HStack(spacing: 0) {
            AXToken(token: "sukiru.sidebar.\(surface.rawValue)")
            Label(title, systemImage: icon)
        }
    }

    private var shownProjects: [String] { projects.shown(state.projectRoots.sorted()) }

    private func showLibrary(_ scope: AppState.LibraryScope) {
        state.libraryScope = scope
        state.selectedSkillIDs = []
        state.surface = .library
    }

    private func agentRows(_ shown: [SidebarAgent], counts: AgentIndex.Counts) -> some View {
        ForEach(shown, id: \.self) { agent in
            DisclosureGroup(isExpanded: expansion(of: agent)) {
                agentItems(agent, skillCount: counts.agents[agent.id, default: 0])
            } label: {
                HostLabel(name: agent.name, agentID: agent.id)
                    .accessibilityIdentifier("sukiru.sidebar.agent.\(agent.id)")
                    .contextMenu { agentMenu(agent) }
            }
        }
    }

    private func expansion(of agent: SidebarAgent) -> Binding<Bool> {
        let installed = state.isInstalled(agent)
        let storage = installed ? $collapsedAgents : $expandedLeftoverAgents
        return Binding(
            get: {
                SidebarExpansion.isExpanded(
                    id: agent.id, installed: installed, storage: storage.wrappedValue)
            },
            set: { expanded in
                storage.wrappedValue = SidebarExpansion.storage(
                    id: agent.id, expanded: expanded, installed: installed,
                    storage: storage.wrappedValue)
            })
    }

    /// One row per kind of item the agent has, each its own destination. An
    /// agent that is not installed lists only the kinds it still holds.
    @ViewBuilder
    private func agentItems(_ agent: SidebarAgent, skillCount: Int) -> some View {
        let installed = state.isInstalled(agent)
        if agent.readsSkills, installed || skillCount > 0 {
            agentItem(
                "Skills", icon: "square.stack", token: "skills.\(agent.id)",
                help: "Show the user skills this agent reads", agent: agent
            )
            .badge(skillCount)
            .tag(Destination.agentSkills(agent))
        }
        if let host = agent.plugins, installed || state.holdsItems(host) {
            agentItem(
                "Plugins", icon: "puzzlepiece.extension", token: "plugins.\(host.rawValue)",
                help: "Show plugins managed by this host", agent: agent
            )
            .badge(state.pluginInstallations(for: host).count)
            .tag(Destination.plugins(host))
        }
        if let host = agent.hooks, installed || state.holdsItems(host) {
            agentItem(
                "Hooks", icon: "bolt.horizontal", token: "hooks.\(host.rawValue)",
                help: "Inspect lifecycle hooks configured for this host", agent: agent
            )
            .badge(state.hooks(for: host).count)
            .tag(Destination.hooks(host))
        }
        if let host = agent.addOns, installed || !state.extensions(for: host, mcp: false).isEmpty {
            agentItem(
                "Extensions", icon: "shippingbox", token: "extensions.\(host.rawValue)",
                help: "Inspect extensions, packages, and plugins this host loads", agent: agent
            )
            .badge(state.extensions(for: host, mcp: false).count)
            .tag(Destination.extensions(host))
        }
        if let host = agent.mcp, installed || !state.extensions(for: host, mcp: true).isEmpty {
            agentItem(
                "MCP Servers", icon: "server.rack", token: "mcp.\(host.rawValue)",
                help: "Inspect MCP servers this host declares", agent: agent
            )
            .badge(state.extensions(for: host, mcp: true).count)
            .tag(Destination.mcpServers(host))
        }
    }

    private func agentItem(
        _ title: LocalizedStringKey, icon: String, token: String, help: LocalizedStringKey,
        agent: SidebarAgent
    ) -> some View {
        HStack(spacing: 0) {
            AXToken(token: "sukiru.sidebar.\(token)")
            Label(title, systemImage: icon)
        }
        .accessibilityIdentifier("sukiru.sidebar.\(token)")
        .help(help)
        .contextMenu { agentMenu(agent) }
    }

    /// Reordering stays in the menu and in Settings: the system's drag image
    /// for a vibrant sidebar row drops the vibrancy and renders black in Dark
    /// Mode, while Settings' plain list drags correctly.
    private func agentMenu(_ agent: SidebarAgent) -> some View {
        arrangementMenu(
            agent, in: SidebarAgent.all, arrangement: $agents, available: state.isAvailable)
    }

    private func projectRow(_ root: String) -> some View {
        HStack(spacing: 0) {
            AXToken(token: "sukiru.sidebar.project.\(AXTokens.path(root))")
            Label(URL(fileURLWithPath: root).lastPathComponent, systemImage: "folder")
        }
        .lineLimit(1)
        .help(root)
        .contextMenu {
            Button("Show in Finder") {
                state.revealInFinder([root])
            }
            Divider()
            arrangementMenu(root, in: state.projectRoots.sorted(), arrangement: $projects)
            Divider()
            Button("Remove Project", role: .destructive) {
                state.removeProjectRoot(root)
            }
        }
    }

    @ViewBuilder
    private func arrangementMenu<Item: SidebarItem>(
        _ item: Item, in items: [Item], arrangement: Binding<SidebarArrangement>,
        available: @escaping (Item) -> Bool = { _ in true }
    ) -> some View {
        let shown = arrangement.wrappedValue.shown(items, available: available)
        Button("Move Up") {
            arrangement.wrappedValue.move(item, by: -1, in: items, available: available)
        }
        .disabled(shown.first == item)
        Button("Move Down") {
            arrangement.wrappedValue.move(item, by: 1, in: items, available: available)
        }
        .disabled(shown.last == item)
        Divider()
        Button("Hide from Sidebar") { arrangement.wrappedValue.set(item, shown: false, in: items) }
        Button("Customize Sidebar…") { openSettings() }
    }
}

extension View {
    /// Pins the sidebar's footer controls; on macOS 26+ as a bar, so the list
    /// keeps the system's bottom scroll-edge treatment.
    @ViewBuilder
    fileprivate func sidebarFooter<Bar: View>(@ViewBuilder _ footer: () -> Bar) -> some View {
        if #available(macOS 26.0, *) {
            safeAreaBar(edge: .bottom, spacing: 0, content: footer)
        } else {
            safeAreaInset(edge: .bottom, spacing: 0, content: footer)
        }
    }
}
