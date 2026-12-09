import SukiruCore
import SwiftUI

struct HookLibraryView: View {
    @Environment(AppState.self) private var state
    @State private var search = ""

    private var hooks: [AgentHook] {
        state.filteredHooks(for: state.hookState.host, search: search)
    }

    var body: some View {
        @Bindable var state = state
        List(selection: $state.hookState.selectedID) {
            hookSection("Needs Attention", entries: state.attentionHooks(in: hooks))
            hookSection(
                "Managed Hooks",
                entries: state.managedHooks(in: hooks))
            hookSection(
                "Other Hooks",
                entries: state.otherHooks(in: hooks))
            if !issues.isEmpty {
                Section("Inspection Issues") {
                    ForEach(issues) { issue in
                        VStack(alignment: .leading) {
                            Text(verbatim: issue.message)
                            Text(verbatim: issue.path).font(.caption).foregroundStyle(.secondary)
                            Button("Show in Finder") { state.revealInFinder([issue.path]) }
                                .accessibilityIdentifier("sukiru.hooks.issue.reveal.\(issue.id)")
                                .help("Reveal the hook source without changing it")
                        }
                    }
                }
            }
        }
        .listStyle(.inset)
        .navigationTitle(Text(verbatim: state.hookState.host.displayName))
        .navigationSubtitle(Text("\(hooks.count) hooks"))
        .overlay {
            if hooks.isEmpty && issues.isEmpty {
                if search.isEmpty {
                    ContentUnavailableView(
                        "No hooks found", systemImage: "bolt.horizontal",
                        description: Text("This host's settings declare no hooks."))
                } else {
                    ContentUnavailableView.search(text: search)
                }
            }
        }
        .searchable(text: $search, prompt: "Filter Hooks")
        .accessibilityIdentifier("sukiru.hooks.list")
        .help("Inspect configured hooks; scanning never executes them")
        .toolbar {
            ColumnAction {
                Button {
                    state.hookState.editor = .add(state.hookState.host)
                } label: {
                    Label("Add Hook…", systemImage: "plus")
                }
                .disabled(!canAddHooks || state.batchMutationInFlight)
                .accessibilityIdentifier("sukiru.hooks.add")
                .help("Queue a new command hook in a settings file for review")
            }
        }
        .sheet(item: $state.hookState.editor) { target in
            HookEditorSheet(target: target)
        }
    }

    private var issues: [HookInventoryIssue] {
        state.hookInventoryIssues(for: state.hookState.host)
    }

    private var canAddHooks: Bool {
        [.claude, .codex].contains(state.hookState.host) && state.report?.hookInventory != nil
    }

    @ViewBuilder
    private func hookSection(_ title: LocalizedStringKey, entries: [AgentHook]) -> some View {
        if !entries.isEmpty {
            Section {
                ForEach(state.hookScopeGroups(entries), id: \.root) { group in
                    Section {
                        ForEach(group.hooks) { hook in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(verbatim: hook.event).fontWeight(.semibold)
                                    Spacer()
                                    Text(hook.health.title).font(.caption).foregroundStyle(
                                        .secondary)
                                }
                                Text(
                                    verbatim: state.hookProducerTitle(hook) + " · "
                                        + hook.handlerType
                                )
                                .font(.callout)
                                Text(verbatim: hook.source.tier + " · " + hook.source.path)
                                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            .tag(hook.id)
                            .accessibilityIdentifier("sukiru.hooks.row.\(hook.id)")
                        }
                    } header: {
                        ListSectionHeader(
                            title: Text(
                                group.root == state.environment.home
                                    ? String(localized: "User scope")
                                    : URL(fileURLWithPath: group.root).lastPathComponent
                            )
                            .help(group.root),
                            count: group.hooks.count)
                    }
                }
            } header: {
                ListSectionHeader(title: Text(title), count: entries.count)
            }
        }
    }
}
