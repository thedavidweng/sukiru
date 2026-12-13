import SukiruCore
import SwiftUI

struct LibraryCommands: Commands {
    let state: AppState

    var body: some Commands {
        // Sidebar switching shortcuts. Visible in the View
        // menu, so the shortcuts are discoverable in-app.
        CommandGroup(after: .sidebar) {
            sidebarCommand("Library", surface: .library, key: "1")
            sidebarCommand("Health", surface: .health, key: "2")
            sidebarCommand("Pending Changes", surface: .pending, key: "3")
            sidebarCommand("Snapshots", surface: .snapshots, key: "4")
            sidebarCommand("Discover", surface: .search, key: "5")
            Divider()
            // Quick Look in place. ⌘Y mirrors the
            // Finder convention; the shortcut label in this menu is the
            // in-app discoverability surface.
            Button("Quick Look Selected Skill") {
                state.quickLookSelectedSkill()
            }
            .keyboardShortcut("y", modifiers: .command)
            .disabled(!state.canQuickLookSelectedSkill())
            Menu("Selected Skills") {
                SkillsSelectionActions(skills: state.selectedSkills)
                    .environment(state)
            }
            .disabled(state.surface != .library || state.selectedSkills.count < 2)
            // Deep-link without a mouse (Full Keyboard Access off
            // means Tab never reaches the detail button, but menu items
            // stay reachable via ⌘⇧F and Help-menu search).
            Button("Show Problems for Selected Skill") {
                if let skill = state.selectedSkill() {
                    state.showFindings(for: skill)
                }
            }
            .keyboardShortcut("f", modifiers: [.command, .shift])
            .disabled(state.selectedSkill() == nil)
            Button("Show All Problems") {
                state.clearHealthFocus()
            }
            .disabled(state.healthFocus == nil)
            Divider()
            // Reveal without a mouse (keyboard path;
            // Full Keyboard Access off means Tab never reaches the
            // finding-row buttons, but menu items stay reachable).
            Button("Reveal Selected Problems in Library") {
                state.revealFindingsInLibrary(state.selectedFindingEntries())
            }
            .keyboardShortcut("l", modifiers: [.command, .shift])
            .disabled(
                !state.selectedFindingEntries().contains {
                    state.skill(matching: $0.finding) != nil
                })
            Button("Toggle Selected Problem Evidence") {
                state.toggleSelectedFindingEvidence()
            }
            .keyboardShortcut("e", modifiers: [.command, .shift])
            .disabled(state.selectedFindingEntries().isEmpty)
            Divider()
            // Workspace filter without a mouse (keyboard-access audit):
            // the filter-bar option buttons are not Tab stops with Full
            // Keyboard Access off, so ⌥⌘←/→ cycle the filter across
            // "All" and every workspace in report order.
            Button("Show Next Workspace") {
                state.cycleWorkspaceFilter(step: 1)
            }
            .keyboardShortcut(.rightArrow, modifiers: [.command, .option])
            .disabled(!state.canCycleWorkspaceFilter)
            Button("Show Previous Workspace") {
                state.cycleWorkspaceFilter(step: -1)
            }
            .keyboardShortcut(.leftArrow, modifiers: [.command, .option])
            .disabled(!state.canCycleWorkspaceFilter)
            Divider()
            // Project-root management from the menu bar. Remove has no
            // ⌘⌫ shortcut: it would beat the search field's own ⌘⌫.
            Button("Add Project Root…") {
                state.addProjectRootViaPanel()
            }
            .keyboardShortcut("a", modifiers: [.command, .shift])
            Button("Remove Selected Project Root") {
                if case .project(let root) = state.libraryScope {
                    state.removeProjectRoot(root)
                }
            }
            .disabled(!state.isProjectScopeSelected)
            Divider()
            Button("Refresh") {
                state.refresh()
            }
            .keyboardShortcut("r", modifiers: .command)
            Button("Check for Skill Updates") {
                state.checkGitHubUpdates(state.skillsInLibraryScope)
            }
            .disabled(
                state.updateCheck.running
                    || !state.canCheckGitHubUpdates(state.skillsInLibraryScope))
            Button("Update All Skills") {
                state.updateAll(state.skillsInLibraryScope)
            }
            .disabled(
                state.batchMutationInFlight
                    || state.updatableSkills(state.skillsInLibraryScope).isEmpty)
        }
    }

    private func sidebarCommand(
        _ title: LocalizedStringKey, surface: AppState.Surface, key: KeyEquivalent
    ) -> some View {
        Button(title) {
            if surface == .library { state.libraryScope = .all }
            state.surface = surface
        }
        .keyboardShortcut(key, modifiers: .command)
    }
}
