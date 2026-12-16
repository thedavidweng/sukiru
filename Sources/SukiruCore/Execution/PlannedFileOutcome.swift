import Foundation

/// The byte-exact end state a successful direct source edit must produce. Anything else
/// means the captured file was changed outside the reviewed edit and stays in the diff.
enum PlannedFileOutcome: Equatable {
    case bytes(Data)
    case absent

    /// Reads pre-execution file bytes, so the result is the planned result rather than
    /// whatever the file contains after the batch. Operations whose result is not a single
    /// exact file or an absent path keep the conservative before/after report.
    static func outcomes(for commands: [BatchCommand]) -> [Int: [String: PlannedFileOutcome]] {
        var result: [Int: [String: PlannedFileOutcome]] = [:]
        for (index, command) in commands.enumerated() {
            let outcomes = outcomes(of: command)
            if !outcomes.isEmpty { result[index] = outcomes }
        }
        return result
    }

    /// The outcomes of commands that actually succeeded, in execution order.
    static func successful(
        _ planned: [Int: [String: PlannedFileOutcome]], records: [CommandExecution]
    ) -> [String: PlannedFileOutcome] {
        var result: [String: PlannedFileOutcome] = [:]
        for (index, record) in records.enumerated() where record.status == .succeeded {
            for (path, outcome) in planned[index] ?? [:] {
                result[path] = outcome
            }
        }
        return result
    }

    /// Removes exact planned end states from a captured before/after diff.
    static func filtering(
        _ diff: BatchDiff, after: RollbackFiles, outcomes: [String: PlannedFileOutcome]
    ) -> BatchDiff {
        let entries = diff.entries.filter { entry in
            !isPlanned(entry.path, after: after, outcomes: outcomes)
        }
        // The planned edits did change files, so an emptied diff is not "nothing changed".
        if entries.isEmpty, !diff.entries.isEmpty {
            return BatchDiff(
                entries: entries,
                summary: ["No unexpected changes: every changed file matches the planned result."])
        }
        return BatchDiff(entries: entries, summary: Differ.summary(for: entries))
    }

    private static func isPlanned(
        _ path: String, after: RollbackFiles, outcomes: [String: PlannedFileOutcome]
    ) -> Bool {
        if let outcome = outcomes[path], outcome.matches(after.entries[path]) {
            return true
        }
        return outcomes.contains { root, outcome in
            guard case .absent = outcome else { return false }
            return path.hasPrefix(root + "/") && after.entries[path] == nil
        }
    }

    private func matches(_ entry: RollbackFiles.Entry?) -> Bool {
        switch self {
        case .bytes(let data):
            entry?.kind == "file" && entry?.detail == SnapshotStore.sha256Hex(data)
        case .absent:
            entry == nil
        }
    }

    private static func outcomes(of command: BatchCommand) -> [String: PlannedFileOutcome] {
        guard let operation = command.fileOperation else { return [:] }
        switch operation {
        case .replaceHookSource(let path, _, let contents):
            return Data(base64Encoded: contents).map { [path: .bytes($0)] } ?? [:]
        case .replaceConfigSource(let path, _, let contents, _, _):
            return Data(base64Encoded: contents).map { [path: .bytes($0)] } ?? [:]
        case .editAgentConfig(let path, let hash, let encoded):
            return editOutcome(path: path, hash: hash, encoded: encoded).map { [path: $0] } ?? [:]
        case .removeHermesPlugin(let path, _, let name):
            return hermesOutcome(path: path, name: name).map { [path: $0] } ?? [:]
        case .deleteHookHelper(let path, _), .deleteAgentExtension(let path, _):
            return [path: .absent]
        default:
            return [:]
        }
    }

    private static func editOutcome(
        path: String, hash: String, encoded: String
    ) -> PlannedFileOutcome? {
        guard
            let edits = try? JSONDecoder().decode(
                [AgentConfigEdit].self, from: Data(encoded.utf8))
        else { return nil }
        let stored = FileManager.default.contents(atPath: path)
        guard let current = stored ?? (hash == HookFilePrecondition.absent ? Data() : nil),
            let result = try? AgentConfigEdit.apply(edits, to: current)
        else { return nil }
        return .bytes(result)
    }

    private static func hermesOutcome(path: String, name: String) -> PlannedFileOutcome? {
        guard let data = FileManager.default.contents(atPath: path),
            let text = String(bytes: data, encoding: .utf8),
            let replacement = HermesPluginList(text).removing(name)
        else { return nil }
        return .bytes(Data(replacement.utf8))
    }
}
