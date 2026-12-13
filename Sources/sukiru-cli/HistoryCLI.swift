import Foundation
import SukiruCore

struct HistoryCommand {
    enum Action { case prune, clear }

    var action: Action
    var output: OutputOptions
    var yes = false

    func run() throws {
        let retention = HistoryRetention(environment: try cliEnvironment())
        let result: HistoryPruneResult
        do {
            switch action {
            case .prune:
                result = try retention.prune()
            case .clear:
                guard yes else {
                    throw CLIError(
                        "Clearing history removes every snapshot and record, so no batch can be "
                            + "rolled back afterwards; supply --yes to confirm")
                }
                result = try retention.clear()
            }
        } catch let error as ExecutionError {
            throw CLIError(error.message)
        }
        let size = ByteCountFormatter.string(
            fromByteCount: result.reclaimedBytes, countStyle: .file)
        try output.render(
            result,
            lines: [
                "Removed \(result.removedBatches.count) batches (\(size)); "
                    + "\(result.remainingBatches) remain."
            ])
    }
}

extension CLI {
    static let historyCommands: [CLICommand] = [
        CLICommand(
            path: "history",
            abstract: "Apply or clear the snapshot and execution-record retention policy.",
            options: []),
        CLICommand(
            path: "history prune",
            abstract: "Prune history with the limits in settings.json; the newest batch stays.",
            options: outputOptions
        ) { arguments in
            try HistoryCommand(action: .prune, output: OutputOptions(arguments)).run()
        },
        CLICommand(
            path: "history clear",
            abstract:
                "Remove all snapshots and execution records; batches can no longer be rolled back.",
            options: outputOptions + [
                CLIOption(
                    "yes", takesValue: false, help: "Confirm clearing all history.")
            ]
        ) { arguments in
            try HistoryCommand(
                action: .clear, output: OutputOptions(arguments), yes: arguments.flag("yes")
            ).run()
        }
    ]
}

extension CLI {
    static let storageCommand = CLICommand(
        path: "storage",
        abstract: "Inspect cold agent history on APFS. Compression is opt-in.",
        options: [
            CLIOption(
                "host", takesValue: true,
                help: "Limit to claude-code, codex, devin, droid, grok or omp."),
            CLIOption(
                "compress", takesValue: false,
                help: "Compress verified copies of idle files at least seven days old."),
            CLIOption("dry-run", takesValue: false, help: "Preview candidates without writing."),
            CLIOption("yes", takesValue: false, help: "Confirm without prompting."),
            CLIOption(
                "confirm-dangerous", takesValue: false,
                help: "Acknowledge file replacement without a history snapshot.")
        ] + outputOptions
    ) { arguments in
        let storage = try AgentStorage(
            environment: cliEnvironment(), host: arguments.string("host"))
        let output = OutputOptions(arguments)
        let mutation = try MutationOptions(arguments)
        let preview = try storage.report()
        let lines = preview.map {
            let size = ByteCountFormatter.string(
                fromByteCount: $0.allocatedBytes, countStyle: .file)
            return "\($0.host): \($0.files) candidates (\(size) allocated)"
        }
        guard arguments.flag("compress"), !mutation.dryRun, !preview.isEmpty else {
            try output.render(
                preview, lines: lines.isEmpty ? ["No eligible agent history."] : lines)
            return
        }
        if !output.json { print(lines.joined(separator: "\n")) }
        emitError(
            "Close these agents first. Verified replacements have no Sukiru rollback snapshot.")
        try mutation.confirm(dangerous: true, prompt: "Compress eligible agent history? [y/N]")
        let result = try storage.report(compress: true)
        try output.render(
            result,
            lines: result.map {
                let saved = ByteCountFormatter.string(
                    fromByteCount: $0.savedBytes, countStyle: .file)
                return "\($0.host): compressed \($0.compressed) of \($0.files), saved \(saved)"
            })
    }
}
