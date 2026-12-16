import SukiruCore
import SwiftUI

/// Every user-scope MCP server across all hosts, grouped by server name so one
/// server declared by several agents can be switched or removed everywhere at
/// once. Members a host cannot switch carry that host's documented limit; the
/// group actions queue only members with a documented route, and the batch is
/// reviewed in Pending Changes before anything runs.
struct MCPServersView: View {
    @Environment(AppState.self) private var state
    @State private var filter = ""

    private var groups: [(name: String, members: [AgentExtension])] {
        let items = state.mcpServers.filter {
            filter.isEmpty
                || $0.name.localizedCaseInsensitiveContains(filter)
                || ($0.detail ?? "").localizedCaseInsensitiveContains(filter)
        }
        let grouped = Dictionary(grouping: items, by: \.name)
        return grouped.keys.sorted().map { name in
            (name, (grouped[name] ?? []).sorted { $0.host.agentID < $1.host.agentID })
        }
    }

    var body: some View {
        List {
            ForEach(groups, id: \.name) { group in
                Section {
                    ForEach(group.members) { item in
                        row(item)
                    }
                } header: {
                    header(group)
                }
            }
        }
        .listStyle(.inset)
        .navigationTitle("MCP Servers")
        .navigationSubtitle(Text("\(state.mcpServers.count) servers"))
        .searchable(text: $filter, placement: .toolbar, prompt: Text("Filter MCP Servers"))
        .accessibilityIdentifier("sukiru.mcpServers.list")
        .help("Inspect and switch MCP servers across every agent; scanning never runs them")
        .overlay {
            if groups.isEmpty {
                if filter.isEmpty {
                    ContentUnavailableView(
                        "No MCP servers found",
                        systemImage: "server.rack",
                        description: Text("No agent's user configuration declares one."))
                } else {
                    ContentUnavailableView.search(text: filter)
                }
            }
        }
    }

    /// The shared server name, how many agents declare it, and the group actions.
    private func header(_ group: (name: String, members: [AgentExtension])) -> some View {
        let leftovers = group.members.filter { state.isMCPLeftover($0) }
        return HStack(spacing: 8) {
            Text(verbatim: group.name).lineLimit(1)
            Text(group.members.count, format: .number)
                .monospacedDigit().foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Button("Disable everywhere") {
                state.queueExtensionGroup(group.members, action: .disable)
            }
            .axButtonToken("sukiru.mcpServers.disableAll.\(group.name)")
            .help("Queue the documented switch in every installed agent that has one, then review")
            if !leftovers.isEmpty {
                Button("Clean up leftovers") {
                    state.queueExtensionGroup(leftovers, action: .remove)
                }
                .axButtonToken("sukiru.mcpServers.cleanLeftovers.\(group.name)")
                .help("Queue removal of entries whose agents are not installed, then review")
            }
            Button("Remove everywhere") {
                state.queueExtensionGroup(group.members, action: .remove)
            }
            .axButtonToken("sukiru.mcpServers.removeAll.\(group.name)")
            .help("Queue removal in every agent whose settings Sukiru can edit, then review")
        }
        .buttonStyle(.borderless)
    }

    private func row(_ item: AgentExtension) -> some View {
        let leftover = state.isMCPLeftover(item)
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                HostLabel(name: item.host.displayName, agentID: item.host.agentID)
                Spacer()
                if leftover {
                    Text("Not installed").foregroundStyle(.secondary)
                } else if item.enabled == false {
                    Text("Disabled").foregroundStyle(.secondary)
                }
                if let action = state.queuedExtensionAction(item) {
                    Text(action.queuedTitle).foregroundStyle(.orange)
                }
            }
            if let detail = item.detail {
                Text(verbatim: detail)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            if let limit = item.toggleLimit, !leftover {
                Text(verbatim: limit).font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityIdentifier("sukiru.mcpServers.row.\(item.id)")
    }
}
