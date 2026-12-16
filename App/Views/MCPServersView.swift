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
        @Bindable var state = state
        List(selection: $state.hookState.selectedExtensionID) {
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

    /// The shared server name, how many agents declare it, and their group actions.
    private func header(_ group: (name: String, members: [AgentExtension])) -> some View {
        let leftovers = group.members.filter { state.isMCPLeftover($0) }
        return HStack(spacing: 8) {
            Text(verbatim: group.name).lineLimit(1)
            Text(group.members.count, format: .number)
                .monospacedDigit().foregroundStyle(.secondary).fixedSize()
            Spacer(minLength: 8)
            Menu {
                groupActions(group, leftovers: leftovers)
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(Text("Actions for \(group.name)"))
            .accessibilityIdentifier("sukiru.mcpServers.actions.\(group.name)")
            .help("More actions for this server")
        }
        .contextMenu {
            groupActions(group, leftovers: leftovers)
        }
    }

    /// Every entry with the group's server name, including members an endpoint filter hides,
    /// so the "Everywhere" actions keep their all-agent scope while filtering.
    private func everywhere(
        _ group: (name: String, members: [AgentExtension])
    ) -> [AgentExtension] {
        state.mcpServers.filter { $0.name == group.name }
    }

    @ViewBuilder
    private func groupActions(
        _ group: (name: String, members: [AgentExtension]), leftovers: [AgentExtension]
    ) -> some View {
        Button("Disable Everywhere") {
            state.queueExtensionGroup(everywhere(group), action: .disable)
        }
        .disabled(state.batchMutationInFlight)
        .axButtonToken("sukiru.mcpServers.disableAll.\(group.name)")
        .help("Queue the documented switch in every installed agent that has one, then review")
        if !leftovers.isEmpty {
            Button("Clean Up Leftovers") {
                state.queueExtensionGroup(leftovers, action: .remove)
            }
            .disabled(state.batchMutationInFlight)
            .axButtonToken("sukiru.mcpServers.cleanLeftovers.\(group.name)")
            .help("Queue removal of entries whose agents are not installed, then review")
        }
        Button("Remove Everywhere…", role: .destructive) {
            state.queueExtensionGroup(everywhere(group), action: .remove)
        }
        .disabled(state.batchMutationInFlight)
        .axButtonToken("sukiru.mcpServers.removeAll.\(group.name)")
        .help("Queue removal in every agent whose settings Sukiru can edit, then review")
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
        .tag(item.id)
        .accessibilityIdentifier("sukiru.mcpServers.row.\(item.id)")
    }
}
