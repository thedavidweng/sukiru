import SukiruCore
import SwiftUI

/// The single confirmation every batch needs before it runs: what will
/// change in plain words, the exact commands one click away, then progress
/// and the result with Undo. A snapshot is taken before the first command,
/// so a confirmed batch stays reversible (ADR-0007).
struct BatchConfirmSheet: View {
    @Environment(AppState.self) private var state
    /// Undo asks for confirmation inside this sheet rather than stacking a
    /// dialog on it; the window-level rollback confirmation cannot present
    /// over a sheet anyway.
    @State private var confirmingUndo = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if state.batchMutationInFlight {
                running
            } else if let batch = state.pendingBatch {
                proposal(batch)
            } else if state.lastExecutionRecord != nil || state.lastExecutionFailure != nil {
                result
            } else {
                nothingToRun
            }
        }
        .padding(24)
        .frame(width: 560)
        .interactiveDismissDisabled(state.batchMutationInFlight)
    }

    // MARK: - proposal

    private func proposal(_ batch: CommandBatch) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SheetTitle(token: "sukiru.confirm.title", title: "Review Changes")
            VStack(alignment: .leading, spacing: 6) {
                ForEach(BatchSummary(batch).lines, id: \.self) { line in
                    Label(line, systemImage: "checkmark.circle")
                }
            }
            if batch.requiresEffectsApproval {
                effectsConsent(batch)
            } else if !batch.commands.allSatisfy({ $0.dangerFlags.isEmpty }) {
                Label {
                    Text("confirm.caution")
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .symbolRenderingMode(.multicolor)
                }
                .font(.callout)
            }
            skillsDownloadNotice(batch)
            skippedList
            DisclosureGroup("Show Commands (\(batch.commands.count))") {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(batch.commands.enumerated()), id: \.offset) { pair in
                            commandLine(pair.element)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 220)
            }
            Text("confirm.snapshot")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            proposalButtons
        }
    }

    private func effectsConsent(_ batch: CommandBatch) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("plugin.effects.explanation")
                .fixedSize(horizontal: false, vertical: true)
            ForEach(Array(batch.commands.enumerated()), id: \.offset) { _, command in
                if command.dangerFlags.contains(where: \.requiresEffectsApproval) {
                    Text(verbatim: command.intent).font(.caption).textSelection(.enabled)
                }
            }
            Toggle(
                "I agree to the disclosed plugin and external state effects",
                isOn: Binding(
                    get: { state.effectsApprovedBatchID == batch.id },
                    set: { state.effectsApprovedBatchID = $0 ? batch.id : nil })
            )
            .accessibilityIdentifier("sukiru.confirm.pluginEffects")
            .help("Consent applies only to this batch and does not bypass host approvals")
        }
    }

    /// Confirming is what downloads a skills CLI not yet on this Mac, so the
    /// sheet says so before the user agrees.
    @ViewBuilder private func skillsDownloadNotice(_ batch: CommandBatch) -> some View {
        let runsSkills = batch.commands.contains { $0.argv.starts(with: ["npx", "skills"]) }
        if runsSkills && state.capabilities?.npx.reason == .notDownloaded {
            Label {
                Group {
                    if let version = state.skillsLatestVersion {
                        Text("confirm.downloadsSkillsCLI \(version)")
                    } else {
                        Text("confirm.downloadsSkillsCLI")
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "arrow.down.circle")
            }
            .font(.callout)
        }
    }

    private var proposalButtons: some View {
        HStack {
            Spacer()
            Button("Cancel") {
                state.dismissBatchConfirm()
            }
            .keyboardShortcut(.cancelAction)
            .axButtonToken("sukiru.confirm.cancel")
            // No count: one command can update several skills, so a command
            // count would disagree with the summary above.
            Button("Apply") {
                state.executePendingBatch()
            }
            .keyboardShortcut(.defaultAction)
            .disabled(!state.canExecutePendingBatch)
            .axButtonToken("sukiru.confirm.apply", disabled: !state.canExecutePendingBatch)
        }
    }

    private func localizedSummary(_ command: BatchCommand) -> String? {
        FileOperation.localizedSummary(argv: command.argv, displayString: command.displayString)
    }

    private func commandLine(_ command: BatchCommand) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if let summary = localizedSummary(command) {
                Text(verbatim: summary)
                    .font(.caption.weight(.medium))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(verbatim: command.displayString)
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(command.reviewNotes, id: \.self) {
                Text(verbatim: $0)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(state.reviewedHooks(for: command)) { hook in
                HookReviewEntry(hook: hook)
            }
            ForEach(state.reviewedHookChanges(for: command)) { change in
                HookChangeReviewEntry(change: change)
            }
            if !command.atRiskSkills.isEmpty {
                Text("command.atRisk \(command.atRiskList)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private var skippedList: some View {
        if !state.fixSkipped.isEmpty {
            DisclosureGroup("Not included (\(state.fixSkipped.count))") {
                VStack(alignment: .leading, spacing: 4) {
                    Text("confirm.skipped.explanation")
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(state.fixSkipped, id: \.self) { reason in
                        Text(verbatim: reason)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - running / result

    private var running: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                ProgressView()
                    .controlSize(.small)
                AXToken(token: "sukiru.confirm.running")
                Text("Applying changes…")
                    .foregroundStyle(.secondary)
            }
            BatchOutputView(log: state.batchOutput)
        }
    }

    private var result: some View {
        VStack(alignment: .leading, spacing: 14) {
            PendingResultBanners()
            if confirmingUndo, let record = state.lastExecutionRecord {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Roll Back This Batch?")
                        .font(.headline)
                    Text("snapshots.rollback.message")
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Spacer()
                        Button("Cancel") {
                            confirmingUndo = false
                        }
                        .keyboardShortcut(.cancelAction)
                        .axButtonToken("sukiru.confirm.undoCancel")
                        .help("Keep the changes")
                        Button("Roll Back", role: .destructive) {
                            state.rollbackBatch(record.batchID)
                            state.dismissBatchConfirm()
                        }
                        .disabled(!state.canRollback(batchID: record.batchID))
                        .axButtonToken("sukiru.confirm.rollBack")
                        .help("Roll back this batch")
                    }
                }
            } else {
                HStack {
                    if let record = state.lastExecutionRecord {
                        Button("Undo…") {
                            confirmingUndo = true
                        }
                        .disabled(!state.canRollback(batchID: record.batchID))
                        .axButtonToken("sukiru.confirm.undo")
                    }
                    Spacer()
                    Button("Done") {
                        state.dismissBatchConfirm()
                    }
                    .keyboardShortcut(.defaultAction)
                    .axButtonToken("sukiru.confirm.done")
                }
            }
        }
    }

    private var nothingToRun: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Nothing to Change")
                .font(.headline)
            skippedList
            HStack {
                Spacer()
                Button("OK") {
                    state.dismissBatchConfirm()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
    }
}
