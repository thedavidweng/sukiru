import SukiruCore
import SwiftUI

struct RepairCommands: Commands {
    let state: AppState

    var body: some Commands {
        // The repair flow, fully keyboard-operable.
        // Full Keyboard Access off means the Pending/Snapshots buttons
        // are not Tab stops, so every step — fix deep-link, decision,
        // batch confirmation, execute, discard, rollback — has a menu
        // command here.
        CommandMenu("Repair") {
            Button("Fix Selected Finding…") {
                if let finding = state.selectedFinding() {
                    state.beginRepair(for: finding)
                }
            }
            .keyboardShortcut("f", modifiers: [.command, .option])
            .disabled(
                state.batchMutationInFlight
                    || state.selectedFinding().map {
                        !state.repairOptions(for: $0).contains { $0.action != .leave }
                    } != false)
            Button("Queue Selected Fixes") {
                state.queueFixes(state.selectedFindingEntries())
            }
            .disabled(
                state.batchMutationInFlight || state.selectedFindingEntries().isEmpty
                    || state.fixableEntries(state.selectedFindingEntries()).count
                        != state.selectedFindingEntries().count
            )
            Divider()
            decisionCommand(.update, key: "u")
            decisionCommand(.cleanup, key: "d")
            decisionCommand(.adopt, key: "a")
            decisionCommand(.arbitrate, key: "t")
            decisionCommand(.leave, key: "l")
            Divider()
            Button("Execute Batch") {
                state.executePendingBatch()
            }
            .keyboardShortcut("e", modifiers: [.command, .option])
            .disabled(!state.canExecutePendingBatch)
            Button("Discard Batch") {
                state.dismissBatchConfirm()
            }
            .keyboardShortcut("x", modifiers: [.command, .option])
            .disabled(state.pendingBatch == nil || state.batchMutationInFlight)
            Divider()
            Button("Roll Back Selected Batch") {
                state.rollbackSelectedBatch()
            }
            .keyboardShortcut("b", modifiers: [.command, .option])
            .disabled(!state.canRollbackSelectedBatch)
        }
    }

    /// A repair-decision menu command: enabled only while a draft is open
    /// AND the decision is available (never capability-blocked — a blocked
    /// decision shows its hint in Pending Changes instead).
    private func decisionCommand(_ action: DecisionAction, key: KeyEquivalent) -> some View {
        Button {
            state.chooseRepair(action)
        } label: {
            Text(action.title)
        }
        .keyboardShortcut(key, modifiers: [.command, .option])
        .disabled(!state.repairActionAvailable(action))
    }
}
