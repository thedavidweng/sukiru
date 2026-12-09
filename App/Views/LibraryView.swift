import SukiruCore
import SwiftUI

/// The Library surface: every skill every host sees, grouped per
/// workspace with project vs user scope separated. Rows carry
/// `sukiru.library.skillRow.<name>` labels and ownership badges
/// (`sukiru.library.badge.ownership.<name>`); internal skills carry
/// `sukiru.library.badge.internal.<name>`.
///
/// The list is a one-column `Table`: with hundreds of variable-height rows,
/// a SwiftUI `List` re-enters AppKit's row-height cache when its rows change
/// and logs an NSTableView reentrancy warning that AppKit says will become an
/// assert. Rows stay in the AX tree and pointer/keyboard scrolling reaches them.
struct LibraryView: View {
    @Environment(AppState.self) private var state

    /// Name filter, transient view state (the app keeps no ledger).
    @State private var filter = ""
    @State private var attentionOnly = false
    @State private var ownershipFilter: Ownership?
    /// Sections the user collapsed, keyed by `LibrarySkillGroup.id`.
    @State private var collapsedGroups: Set<String> = []
    @State private var showingHostRemoval = false

    var body: some View {
        let groups =
            state.report.map {
                state.libraryGroups(
                    in: $0, attentionOnly: attentionOnly, ownershipFilter: ownershipFilter,
                    filter: filter)
            } ?? []
        Group {
            switch state.scanStatus.outcome {
            case .none:
                loadingState
            case .homeMissing(let path):
                homeMissingState(path)
            case .failed(let message):
                failureState(message)
            case .loaded:
                loadedState(groups)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(libraryTitle)
        .navigationSubtitle(Text("\(groups.reduce(0) { $0 + $1.skills.count }) skills"))
        .toolbar { libraryToolbar }
        .modifier(UpdateCheckFailureAlert())
        .sheet(isPresented: $showingHostRemoval) {
            HostRemovalSheet()
        }
    }

    private var isFiltering: Bool { attentionOnly || ownershipFilter != nil }

    /// A Mail-style filter: the symbol fills while any filter is active, so a
    /// shortened list never looks like a smaller library.
    private var filterMenu: some View {
        Menu {
            Picker("Show", selection: $attentionOnly) {
                Text("All Skills").tag(false)
                Text("Needs Attention").tag(true)
            }
            .pickerStyle(.inline)
            Picker("Installer", selection: $ownershipFilter) {
                Text("Any Installer").tag(Ownership?.none)
                Text("Vercel").tag(Ownership?.some(.vercel))
                Text("GitHub").tag(Ownership?.some(.github))
                Text("Managed by pnpm").tag(Ownership?.some(.pnpm))
                Text("Double-booked").tag(Ownership?.some(.doubleBooked))
                Text("Ownerless").tag(Ownership?.some(.ownerless))
                Text("Agent-managed").tag(Ownership?.some(.agent))
            }
            .pickerStyle(.inline)
        } label: {
            Label("Filter skills", systemImage: "line.3.horizontal.decrease.circle")
                .symbolVariant(isFiltering ? .fill : .none)
        }
        .help("Filter skills by status or installer")
    }

    private var libraryTitle: Text {
        switch state.libraryScope {
        case .all: Text("Library")
        case .user: Text("User Library")
        case .project(let root): Text(verbatim: URL(fileURLWithPath: root).lastPathComponent)
        case .agent(let agent): Text(verbatim: agent.name)
        }
    }

    // MARK: - states

    private var loadingState: some View {
        SurfaceLoadingState(token: "sukiru.library.loading", title: "Loading library…")
    }

    private func homeMissingState(_ path: String) -> some View {
        // swiftlint:disable line_length
        let guidance: LocalizedStringKey =
            "The library root (SUKIRU_HOME) does not exist. Fix the path and press Refresh, or relaunch with a valid root."
        // swiftlint:enable line_length
        return ContentUnavailableView {
            HStack(spacing: 0) {
                AXToken(token: "sukiru.library.error")
                Label("Library root not found", systemImage: "exclamationmark.triangle")
            }
        } description: {
            VStack(spacing: 8) {
                Text(path)
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
                Text(guidance)
            }
        }
    }

    private func failureState(_ message: String) -> some View {
        SurfaceFailureState(token: "sukiru.library.error", title: "Scan failed", message: message)
    }

    @ViewBuilder
    private func loadedState(_ groups: [LibrarySkillGroup]) -> some View {
        if let report = state.report, !report.skills.isEmpty {
            skillList(groups)
        } else {
            // swiftlint:disable line_length
            let emptyNote: LocalizedStringKey =
                "This library has no skill installations. Install skills with the official CLIs, or add a project root in Settings."
            // swiftlint:enable line_length
            ContentUnavailableView {
                HStack(spacing: 0) {
                    AXToken(token: "sukiru.library.empty")
                    Label("No skills found", systemImage: "square.stack")
                }
            } description: {
                Text(emptyNote)
            }
        }
    }

    // MARK: - skill list

    private func skillList(_ groups: [LibrarySkillGroup]) -> some View {
        ScrollViewReader { proxy in
            skillListContent(groups)
                // The Health → Library deep-link must land with the implicated row visible,
                // not merely selected somewhere offscreen.
                .onChange(of: state.selectedSkillIDs) { _, newSelection in
                    if newSelection.count == 1, let selection = newSelection.first {
                        withAnimation {
                            proxy.scrollTo(selection, anchor: .center)
                        }
                    }
                }
                .onAppear {
                    if let selection = state.selectedSkill()?.selfID {
                        proxy.scrollTo(selection, anchor: .center)
                    }
                }
        }
    }

    private func skillListContent(_ groups: [LibrarySkillGroup]) -> some View {
        let visible = groups.flatMap(\.skills)
        return Group {
            if state.libraryScope == .all {
                skillTable(visible) {
                    ForEach(groups) { group in
                        Section(isExpanded: expansion(of: group)) {
                            ForEach(group.skills.map(LibraryRow.init)) { TableRow($0) }
                        } header: {
                            header(group)
                        }
                    }
                }
            } else {
                skillTable(visible) {
                    ForEach(visible.map(LibraryRow.init)) { TableRow($0) }
                }
            }
        }
        .searchable(text: $filter, placement: .toolbar, prompt: Text("Filter Skills"))
        .onChange(of: visible.map(\.selfID), initial: true) { _, visible in
            state.selectedSkillIDs.formIntersection(visible)
        }
        .overlay {
            if groups.isEmpty && !filter.isEmpty {
                ContentUnavailableView.search(text: filter)
            } else if groups.isEmpty && isFiltering {
                ContentUnavailableView {
                    Label("No matching skills", systemImage: "line.3.horizontal.decrease.circle")
                } actions: {
                    Button("Clear Filters") {
                        attentionOnly = false
                        ownershipFilter = nil
                    }
                }
            } else if groups.isEmpty {
                ContentUnavailableView("No skills in this scope", systemImage: "square.stack")
            }
        }
    }

    @ViewBuilder
    private func skillTable<Rows: TableRowContent>(
        _ visible: [Skill], @TableRowBuilder<LibraryRow> rows: () -> Rows
    ) -> some View where Rows.TableRowValue == LibraryRow {
        @Bindable var state = state
        Table(of: LibraryRow.self, selection: $state.selectedSkillIDs) {
            TableColumn("Skill") { row in
                SkillRow(model: state.rowModel(for: row.skill))
                    .equatable()
            }
        } rows: {
            rows()
        }
        .tableColumnHeaders(.hidden)
        .tableStyle(.inset(alternatesRowBackgrounds: false))
        .contextMenu(forSelectionType: String.self) { ids in
            let skills = visible.filter { ids.contains($0.selfID) }
            if skills.count == 1, let skill = skills.first {
                SkillContextMenu(skill: skill)
            } else if !skills.isEmpty {
                SkillsSelectionActions(skills: skills)
            }
        }
    }

    // MARK: - grouping

    private func expansion(of group: LibrarySkillGroup) -> Binding<Bool> {
        Binding(
            get: { !collapsedGroups.contains(group.id) },
            set: { expanded in
                if expanded {
                    collapsedGroups.remove(group.id)
                } else {
                    collapsedGroups.insert(group.id)
                }
            })
    }

}

extension LibraryView {
    @ViewBuilder
    private func header(_ group: LibrarySkillGroup) -> some View {
        ListSectionHeader(title: groupTitle(group), count: group.skills.count)
            .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func groupTitle(_ group: LibrarySkillGroup) -> some View {
        switch group.kind {
        case .user:
            AXToken(token: "sukiru.library.section.user")
            Text("User scope")
        case .project(let root):
            AXToken(token: "sukiru.library.section.project.\(AXTokens.path(root))")
            Text(verbatim: URL(fileURLWithPath: root).lastPathComponent)
                .help(root)
        }
    }
}

extension LibraryView {
    @ToolbarContentBuilder fileprivate var libraryToolbar: some ToolbarContent {
        let scoped = state.skillsInLibraryScope
        ColumnAction {
            CheckForUpdatesButton(skills: scoped)
        }
        ColumnAction {
            UpdateAllButton(skills: scoped)
        }
        ColumnAction {
            let disabled = state.report == nil || state.batchMutationInFlight
            Button {
                showingHostRemoval = true
            } label: {
                Label("Remove Skills from Agent…", systemImage: "person.crop.circle.badge.minus")
            }
            .disabled(disabled)
            .axButtonToken("sukiru.library.hostRemoval", disabled: disabled)
            .help("Remove the skills one agent loads in one scope (adds to Pending Changes)")
        }
        ColumnAction {
            filterMenu
        }
    }
}

/// One Library table row, identified the way `AppState` selects skills.
private struct LibraryRow: Identifiable {
    let skill: Skill
    var id: String { skill.selfID }
}
