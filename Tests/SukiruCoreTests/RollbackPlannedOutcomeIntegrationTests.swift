import Foundation
import Testing

@testable import SukiruCore

@Suite("Planned direct edit diff", .serialized)
struct RollbackPlannedOutcomeIntegrationTests {
    @Test("A direct edit's exact result is not a post-execution difference")
    func plannedEditIsNotADifference() throws {
        let tree = try TempTree()
        let config = try tree.file(
            "host/config.json",
            contents: #"{"mcpServers":{"x":{"command":"/missing"},"keep":{"command":"/bin/sh"}}}"#)
        let command = try configEditCommand(path: config)
        let result = try CLIExecutor(environment: ExecutorTestSupport.environment(home: tree.path))
            .execute(
                batch: ExecutorTestSupport.batch(commands: [command]),
                report: ExecutorTestSupport.userReport(home: tree.path))
        #expect(result.record.batchStatus == .succeeded)
        #expect(result.record.diff.entries.isEmpty)
        #expect(result.record.diff.summary.first?.hasPrefix("No changes:") == true)
        let edited = try String(contentsOfFile: config, encoding: .utf8)
        #expect(!edited.contains(#""x""#))
    }

    @Test("A later outside change to a directly edited file is still a difference")
    func outsideChangeAfterPlannedEditIsReported() throws {
        let tree = try TempTree()
        let config = try tree.file(
            "host/config.json",
            contents: #"{"mcpServers":{"x":{"command":"/missing"},"keep":{"command":"/bin/sh"}}}"#)
        let mutate = try tree.executable(
            "bin/mutate",
            contents: """
                #!/bin/sh
                printf '%s' 'outside-change' >> "$HOME/host/config.json"
                """)
        let outside = BatchCommand(
            argv: [mutate], displayString: mutate, owningCLI: .vercel,
            intent: "Stand-in for an outside write", dangerFlags: [], warning: nil)
        let result = try CLIExecutor(environment: ExecutorTestSupport.environment(home: tree.path))
            .execute(
                batch: ExecutorTestSupport.batch(
                    commands: [try configEditCommand(path: config), outside]),
                report: ExecutorTestSupport.userReport(home: tree.path))
        #expect(result.record.batchStatus == .succeeded)
        let entries = result.record.diff.entries.filter { $0.path == config }
        #expect(entries.count == 1)
        #expect(entries.first?.kind == .fileChanged)
        #expect(entries.first?.detail == "captured file state changed")
    }

    private func configEditCommand(path: String) throws -> BatchCommand {
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        let edits = [AgentConfigEdit.jsonMember(keys: ["mcpServers", "x"], value: nil)]
        let encoded = String(bytes: try JSONEncoder().encode(edits), encoding: .utf8) ?? "[]"
        let intent = "Remove x in " + path
        return BatchCommand(
            argv: [
                "sukiru-fileop", "edit-agent-config", path, HookInventoryReader.hash(data), encoded
            ],
            displayString: intent, owningCLI: .file, intent: intent,
            dangerFlags: [.directFileOperation], warning: intent, captureRoots: [path])
    }
}
