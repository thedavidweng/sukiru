import AppKit
import SukiruCore
import SwiftUI

/// A Library row's context menu: the same changes the skill's detail offers,
/// each queued into Pending Changes, then file actions, then the destructive
/// one last. Items the detail hides because they can never apply here are
/// hidden here too; Update and Uninstall stay visible but disabled.
struct SkillContextMenu: View {
    @Environment(AppState.self) private var state

    let skill: Skill

    var body: some View {
        Section {
            changeItems
        }
        .disabled(state.batchMutationInFlight)
        Section {
            if !state.findingEntries(for: skill).isEmpty {
                Button("Show in Health") {
                    state.showFindings(for: skill)
                }
            }
            if let path = skill.placements.first?.path {
                Button("Show in Finder") {
                    state.revealInFinder([path])
                }
                Button("Copy Path") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(path, forType: .string)
                }
            }
        }
        Section {
            destructiveItem
        }
        .disabled(state.batchMutationInFlight)
    }

    private var isLedgerOwned: Bool {
        skill.ownership == .vercel || skill.ownership == .github
    }

    private var orphanFinding: Finding? { state.orphanFinding(for: skill) }

    @ViewBuilder
    private var changeItems: some View {
        if let request = state.queuedLifecycle(for: skill) {
            Button("Remove from Pending Changes") {
                state.removeFromCart(request)
            }
        } else if let item = orphanFinding.flatMap(state.cartItem(for:)) {
            Button("Remove from Pending Changes") {
                state.removeFromCart(item)
            }
        } else if isLedgerOwned {
            Button("Update") {
                state.queueLifecycle(.update, for: skill)
            }
            .disabled(state.lifecycleBlocker(.update, for: skill) != nil)
            pinItem
            migrationItem
            if state.offersRestore(for: skill) {
                Button("Restore Files") {
                    state.queueLifecycle(.restore, for: skill)
                }
            }
        } else if orphanFinding != nil {
            Button("Find Source…") {
                state.findSource(for: skill)
            }
            .disabled(!state.canAdoptFromSource)
        }
    }

    @ViewBuilder
    private var pinItem: some View {
        if state.offersPinChange(for: skill), let github = skill.provenance.github {
            if github.pinned {
                Button("Unpin") {
                    state.queueLifecycle(.unpin, for: skill)
                }
            } else {
                Button("Pin…") {
                    state.librarySheet = .pin(skill)
                }
            }
        }
    }

    @ViewBuilder
    private var migrationItem: some View {
        if state.offersMigration(for: skill) {
            Button(skill.migrationTitle) {
                state.queueLifecycle(.migrate, for: skill)
            }
            .help(skill.migrationHelp)
        }
    }

    @ViewBuilder
    private var destructiveItem: some View {
        let queued =
            state.queuedLifecycle(for: skill) != nil
            || orphanFinding.flatMap(state.cartItem(for:)) != nil
        if !queued && isLedgerOwned {
            Button("Uninstall", role: .destructive) {
                state.queueLifecycle(.uninstall, for: skill)
            }
            .disabled(state.lifecycleBlocker(.uninstall, for: skill) != nil)
        } else if !queued && orphanFinding != nil {
            Button("Queue Deletion", role: .destructive) {
                state.deleteOrphan(skill)
            }
        }
    }
}

/// Group actions are available only when every selected skill supports them.
struct SkillsSelectionActions: View {
    @Environment(AppState.self) private var state
    let skills: [Skill]

    var body: some View {
        Section {
            Button("Update") { state.queueLifecycle(.update, for: skills) }
                .disabled(!state.canQueueLifecycle(.update, for: skills))
                .accessibilityIdentifier("sukiru.library.selection.update")
                .help("Update")
            migrationItem
            if skills.allSatisfy({ state.offersRestore(for: $0) }) {
                Button("Restore Files") { state.queueLifecycle(.restore, for: skills) }
                    .disabled(!state.canQueueLifecycle(.restore, for: skills))
                    .accessibilityIdentifier("sukiru.library.selection.restore")
                    .help("Restore Files")
            }
            if skills.allSatisfy({ $0.provenance.github?.pinned == true }) {
                Button("Unpin") { state.queueLifecycle(.unpin, for: skills) }
                    .disabled(!state.canQueueLifecycle(.unpin, for: skills))
                    .accessibilityIdentifier("sukiru.library.selection.unpin")
                    .help("Unpin")
            }
            if skills.allSatisfy({ state.hasQueuedLibraryChange(for: $0) }) {
                Button("Remove from Pending Changes") {
                    state.removeQueuedLibraryChanges(for: skills)
                }
                .accessibilityIdentifier("sukiru.library.selection.unqueue")
                .help("Remove from Pending Changes")
            }
        }
        .disabled(state.batchMutationInFlight)
        Section {
            let paths = skills.compactMap { $0.placements.first?.path }
            Button("Show in Finder") { state.revealInFinder(paths) }
                .disabled(paths.isEmpty)
                .accessibilityIdentifier("sukiru.library.selection.reveal")
                .help("Show in Finder")
            Button("Copy Path") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(paths.joined(separator: "\n"), forType: .string)
            }
            .disabled(paths.isEmpty)
            .accessibilityIdentifier("sukiru.library.selection.copy")
            .help("Copy Path")
        }
        Section {
            Button("Uninstall", role: .destructive) {
                state.queueUninstall(for: skills)
            }
            .disabled(!state.canUninstall(skills))
            .accessibilityIdentifier("sukiru.library.selection.uninstall")
            .help("Uninstall")
        }
        .disabled(state.batchMutationInFlight)
    }

    /// Group migration leaves one ledger, so every selected skill must
    /// belong to the same one; a mixed selection offers nothing.
    @ViewBuilder
    private var migrationItem: some View {
        if let first = skills.first, state.sharedLedgerOwnership(of: skills) != nil {
            Button(first.migrationTitle) { state.queueLifecycle(.migrate, for: skills) }
                .disabled(!state.canQueueLifecycle(.migrate, for: skills))
                .accessibilityIdentifier("sukiru.library.selection.migrate")
                .help(first.migrationHelp)
        }
    }

}
