import Foundation
import SukiruCore

/// An agent is available to the sidebar when it is installed on this Mac or
/// holds a skill, plugin, hook, or add-on the scan found, so leftovers of an
/// uninstalled agent stay reachable for cleanup. An uninstalled agent's
/// skills count only in folders no installed agent reads: most agents share
/// `~/.agents/skills`. The open agent also stays available, so cleaning up
/// its last item does not pull its row out from under the user.
extension AppState {
    nonisolated static func installedAgentIDs(in environment: SukiruEnvironment) -> Set<String> {
        HostDetector(environment: environment, fileSystem: DefaultFileSystemProbe())
            .installedAgentIDs()
    }

    /// Re-detects installed agents once the login shell's `PATH` is adopted,
    /// so commands outside the launch `PATH` count.
    func refreshInstalledAgents() {
        let environment = Self.makeEnvironment(roots: projectRoots)
        let detection = startAgentDetection()
        Task.detached(priority: .utility) { [weak self] in
            await self?.detectInstalledAgents(in: environment, detection)
        }
    }

    /// Detection reads the live `PATH`, which login-shell adoption replaces
    /// mid-launch, so only the latest started detection publishes.
    func startAgentDetection() -> Int {
        agentDetectionGeneration += 1
        return agentDetectionGeneration
    }

    nonisolated func detectInstalledAgents(
        in environment: SukiruEnvironment, _ detection: Int
    ) async {
        let detected = Self.installedAgentIDs(in: environment)
        await MainActor.run {
            guard detection == agentDetectionGeneration else { return }
            detectedAgentIDs = detected
        }
    }

    var agentIndex: AgentIndex {
        let key = AgentIndex.Key(
            reportRevision: reportRevision, installed: detectedAgentIDs, projectRoots: projectRoots)
        if let cached = derived.agents, cached.key == key { return cached }
        let index = AgentIndex(key: key, state: self)
        derived.agents = index
        return index
    }

    func isInstalled(_ agent: SidebarAgent) -> Bool {
        detectedAgentIDs.contains(agent.id)
            || agent.hostIDs.contains(where: detectedAgentIDs.contains)
    }

    /// The agent whose skills, plugins, hooks, or add-ons are on screen.
    var openAgent: SidebarAgent? {
        switch surface {
        case .plugins: return SidebarAgent.agent(id: pluginHost.agentID)
        case .hooks: return SidebarAgent.agent(id: hookState.host.agentID)
        case .extensions: return SidebarAgent.agent(id: hookState.extensionHost.agentID)
        case .library:
            if case .agent(let agent) = libraryScope { return agent }
            return nil
        default: return nil
        }
    }

    func isAvailable(_ agent: SidebarAgent) -> Bool {
        isInstalled(agent) || openAgent == agent
            || agentIndex.counts.agents[agent.id, default: 0] > 0
            || agent.plugins.map(holdsItems) == true || agent.hooks.map(holdsItems) == true
            || agent.addOns.map { !extensions(for: $0, mcp: false).isEmpty } == true
            || agent.mcp.map { !extensions(for: $0, mcp: true).isEmpty } == true
    }

    func holdsItems(_ host: PluginHost) -> Bool {
        let inventory = report?.pluginInventory
        return !pluginInstallations(for: host).isEmpty
            || inventory?.marketplaces.contains { $0.host == host } == true
            || inventory?.issues.contains { $0.host == host } == true
    }

    func holdsItems(_ host: HookHost) -> Bool {
        !hooks(for: host).isEmpty
            || report?.hookInventory?.issues.contains { $0.host == host } == true
    }
}

/// Per-scan sidebar data: each agent's counted skills folders and which
/// agents read each user skill, so badges and the agent Library scope agree
/// without walking every placement on each render.
struct AgentIndex {
    struct Key: Equatable {
        let reportRevision: Int
        let installed: Set<String>
        let projectRoots: [String]
    }

    struct Counts {
        var all = 0
        var user = 0
        var projects: [String: Int] = [:]
        var agents: [String: Int] = [:]
    }

    let key: Key
    let roots: [String: [String]]
    /// Agent ids per `AppState.skillID`.
    let readers: [String: Set<String>]
    let counts: Counts

    @MainActor
    init(key: Key, state: AppState) {
        let resolver = HostPathResolver(
            environment: state.environment, fileSystem: DefaultFileSystemProbe())
        var roots: [String: [String]] = [:]
        for agent in SidebarAgent.all {
            roots[agent.id] = agent.hostIDs.compactMap(HostTable.host(id:)).flatMap {
                [resolver.globalSkillsRoot(for: $0)] + resolver.legacyGlobalSkillsRoots(for: $0)
            }
        }
        let installedRoots = Set(
            SidebarAgent.all.filter(state.isInstalled).flatMap { roots[$0.id] ?? [] })
        for agent in SidebarAgent.all where !state.isInstalled(agent) {
            roots[agent.id]?.removeAll(where: installedRoots.contains)
        }
        var agentsByRoot: [String: Set<String>] = [:]
        for (agentID, agentRoots) in roots {
            for root in agentRoots { agentsByRoot[root, default: []].insert(agentID) }
        }

        var readers: [String: Set<String>] = [:]
        var counts = Counts()
        for skill in state.report?.skills ?? [] {
            if skill.scope == .user {
                counts.user += 1
                counts.all += 1
                var agents: Set<String> = []
                for placement in skill.placements where !placement.internal {
                    var folder = (placement.path as NSString).deletingLastPathComponent
                    while folder.count > 1 {
                        agents.formUnion(agentsByRoot[folder] ?? [])
                        folder = (folder as NSString).deletingLastPathComponent
                    }
                }
                readers[AppState.skillID(skill)] = agents
                for agent in agents { counts.agents[agent, default: 0] += 1 }
            } else if skill.scope == .project, let root = state.projectRoot(of: skill) {
                counts.projects[root, default: 0] += 1
                counts.all += 1
            }
        }
        self.key = key
        self.roots = roots
        self.readers = readers
        self.counts = counts
    }
}
