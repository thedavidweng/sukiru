import Foundation
import SukiruCore

/// One agent in the sidebar, with every kind of item Sukiru reads for it, so
/// the agent appears once however many kinds it has.
struct SidebarAgent: SidebarItem {
    /// The host table id, also used for agent artwork.
    let id: String
    let name: String
    /// The host table entries whose skills folders this agent reads.
    let hostIDs: [String]
    let plugins: PluginHost?
    let hooks: HookHost?
    let addOns: ExtensionHost?
    let mcp: ExtensionHost?

    var sidebarID: String { id }
    var readsSkills: Bool { !hostIDs.isEmpty }

    /// Host table entries that are another form of the same agent. The
    /// Antigravity app and CLI share `~/.gemini/config`, so one row holds
    /// both skills folders and the plugins and hooks they share.
    private static let variants = ["antigravity": ["antigravity-cli"]]

    /// Every agent, by name. `universal` is the skills CLI's shared store,
    /// not an agent.
    static let all: [SidebarAgent] = {
        let merged = Set(variants.values.joined())
        let ids =
            HostTable.hosts.map(\.id).filter { $0 != "universal" && !merged.contains($0) }
            + PluginHost.allCases.map(\.agentID) + HookHost.allCases.map(\.agentID)
            + ExtensionHost.allCases.map(\.agentID)
        var seen: Set<String> = []
        return ids.filter { seen.insert($0).inserted }.map(SidebarAgent.init)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }()

    private init(id: String) {
        let plugins = PluginHost.allCases.first { $0.agentID == id }
        let hooks = HookHost.allCases.first { $0.agentID == id }
        let extensions = ExtensionHost.allCases.first { $0.agentID == id }
        self.id = id
        self.name =
            plugins?.displayName ?? hooks?.displayName ?? extensions?.displayName
            ?? HostTable.host(id: id)?.displayName ?? id
        self.hostIDs = ([id] + Self.variants[id, default: []]).filter {
            HostTable.host(id: $0) != nil
        }
        self.plugins = plugins
        self.hooks = hooks
        self.addOns = extensions.flatMap { ExtensionHost.addOnHosts.contains($0) ? $0 : nil }
        self.mcp = extensions.flatMap { ExtensionHost.mcpHosts.contains($0) ? $0 : nil }
    }

    static func agent(id: String) -> SidebarAgent? { all.first { $0.id == id } }
}
