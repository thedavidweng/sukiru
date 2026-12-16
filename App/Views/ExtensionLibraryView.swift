import SukiruCore
import SwiftUI

/// One host's add-ons: auto-loaded extensions, packages, plugins, or MCP servers. Sukiru
/// never loads their code.
struct ExtensionLibraryView: View {
    @Environment(AppState.self) private var state
    @State private var filter = ""

    private var host: ExtensionHost { state.hookState.extensionHost }
    private var items: [AgentExtension] {
        state.filteredExtensions(
            for: host, mcp: state.hookState.showsMCP, filter: filter)
    }
    private var categories: [ExtensionCategory] {
        host.categories.filter { ($0 == .mcpServer) == state.hookState.showsMCP }
    }

    var body: some View {
        @Bindable var state = state
        List(selection: $state.hookState.selectedExtensionID) {
            ForEach(categories, id: \.self) { category in
                section(category.title, items.filter { $0.category == category })
            }
        }
        .listStyle(.inset)
        .navigationTitle(Text(verbatim: host.displayName))
        .navigationSubtitle(
            state.hookState.showsMCP
                ? Text("\(items.count) MCP servers") : Text("\(items.count) extensions")
        )
        .searchable(text: $filter, placement: .toolbar, prompt: Text(filterPrompt))
        .onChange(of: host) { _, _ in
            filter = ""
        }
        .onChange(of: state.hookState.showsMCP) { _, _ in
            filter = ""
        }
        .accessibilityIdentifier("sukiru.extensions.list")
        .help("Inspect what this host loads; scanning never runs it")
        .overlay {
            if items.isEmpty {
                if filter.isEmpty {
                    ContentUnavailableView(
                        state.hookState.showsMCP
                            ? "No MCP servers found" : "No extensions found",
                        systemImage: ExtensionIcon.symbol(mcp: state.hookState.showsMCP),
                        description: Text("This host's user configuration declares none."))
                } else {
                    ContentUnavailableView.search(text: filter)
                }
            }
        }
    }

    /// The filter names the list it narrows, as on the hooks and plugins lists.
    private var filterPrompt: LocalizedStringKey {
        state.hookState.showsMCP ? "Filter MCP Servers" : "Filter Extensions"
    }

    @ViewBuilder
    private func section(_ title: LocalizedStringKey, _ entries: [AgentExtension]) -> some View {
        if !entries.isEmpty {
            Section(title) {
                ForEach(entries) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(verbatim: item.name).fontWeight(.semibold)
                            Spacer()
                            if state.isMCPLeftover(item) {
                                Text("Not installed").foregroundStyle(.secondary)
                            } else if item.enabled == false {
                                Text("Disabled").foregroundStyle(.secondary)
                            }
                            if let action = state.queuedExtensionAction(item) {
                                Text(action.queuedTitle).foregroundStyle(.orange)
                            }
                        }
                        if item.producer != "Unknown" {
                            Text(verbatim: item.producer).font(.callout)
                        }
                        Text(verbatim: item.detail ?? item.path)
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .tag(item.id)
                    .accessibilityIdentifier("sukiru.extensions.row.\(item.id)")
                }
            }
        }
    }
}

struct ExtensionDetailView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        if let item = state.selectedExtension {
            let leftover = state.isMCPLeftover(item)
            let canRemove = HookCleanupPlanner.supports(item, action: .remove)
            Form {
                Section {
                    LabeledContent("Host", value: item.host.displayName)
                    LabeledContent("Name", value: item.name)
                    LabeledContent("Status") {
                        if leftover {
                            Text("Not installed")
                        } else {
                            Text(item.statusTitle)
                        }
                    }
                    LabeledContent("Kind") { Text(item.kind.title) }
                    if let scope = item.scopeName, item.category != .mcpServer {
                        LabeledContent("Declared In", value: scope)
                    }
                    if let detail = item.detail {
                        LabeledContent("Source") {
                            Text(verbatim: detail).font(.callout.monospaced())
                        }
                    }
                    LabeledContent("Source App", value: item.producer)
                    Text(verbatim: item.path).font(.callout.monospaced())
                    ForEach(item.evidence, id: \.self) { Text(verbatim: $0) }
                } header: {
                    Text(verbatim: item.name)
                        .font(.title.weight(.semibold))
                        .textCase(nil)
                        .foregroundStyle(.primary)
                        .padding(.bottom, 8)
                }
                Section("Actions") {
                    Button("Show in Finder") { state.revealInFinder([item.path]) }
                        .accessibilityIdentifier("sukiru.extensions.reveal")
                        .help("Reveal the entry without running it")
                    if !leftover {
                        if let limit = item.toggleLimit {
                            Text(verbatim: limit).font(.callout).foregroundStyle(.secondary)
                        } else {
                            if item.enabled != false {
                                Button("Queue Disable") {
                                    state.queueExtension(item, action: .disable)
                                }
                                .disabled(state.batchMutationInFlight)
                                .accessibilityIdentifier("sukiru.extensions.disable")
                                .help(
                                    "Queue the host's command or documented switch that turns this off"
                                )
                            }
                            if item.enabled != true {
                                Button("Queue Enable") {
                                    state.queueExtension(item, action: .enable)
                                }
                                .disabled(state.batchMutationInFlight)
                                .accessibilityIdentifier("sukiru.extensions.enable")
                                .help(
                                    "Queue the host's command or documented switch that turns this on"
                                )
                            }
                        }
                    }
                    if !leftover || canRemove {
                        Button(leftover ? "Queue Cleanup" : "Queue Removal", role: .destructive) {
                            state.queueExtension(item)
                        }
                        .disabled(state.batchMutationInFlight)
                        .accessibilityIdentifier("sukiru.extensions.remove")
                        .help("Queue this exact entry for reviewed, snapshot-protected removal")
                    }
                    if leftover, !canRemove, let limit = item.toggleLimit {
                        Text(verbatim: limit).font(.callout).foregroundStyle(.secondary)
                    }
                    if !leftover {
                        let producerLeftover = state.producerLeftovers.contains {
                            $0.producer == item.producer
                        }
                        if producerLeftover {
                            Button("Queue Source App Leftovers", role: .destructive) {
                                state.queueHookProducer(item.producer, disable: false)
                            }
                            .disabled(state.batchMutationInFlight)
                            .accessibilityIdentifier("sukiru.extensions.removeProducer")
                            .help("Review every hook, extension, and helper this app left behind")
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .textSelection(.enabled)
        } else {
            ContentUnavailableView(
                "Select an entry to inspect it",
                systemImage: ExtensionIcon.symbol(mcp: state.hookState.showsMCP))
        }
    }
}

/// One symbol per extension kind, shared by the list, its empty state and the inspector.
enum ExtensionIcon {
    static func symbol(mcp: Bool) -> String { mcp ? "server.rack" : "shippingbox" }
}

extension AgentExtension {
    var statusTitle: LocalizedStringKey {
        switch enabled {
        case true?: "Enabled"
        case false?: "Disabled"
        case nil: "Unknown"
        }
    }

    var toggleLimit: String? { HookCleanupPlanner.toggleLimit(self) }
}

extension ExtensionAction {
    var queuedTitle: LocalizedStringKey {
        switch self {
        case .remove: "Removal Queued"
        case .disable: "Disable Queued"
        case .enable: "Enable Queued"
        }
    }
}

extension AgentExtension.Kind {
    var title: LocalizedStringKey {
        switch self {
        case .file: "File"
        case .directory: "Folder"
        case .link: "Link"
        case .enabledEntry: "Enabled Entry"
        case .configEntry: "Configuration Entry"
        }
    }
}
