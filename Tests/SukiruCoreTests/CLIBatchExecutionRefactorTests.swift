import Foundation
import Testing

@testable import SukiruCore

private final class RollbackOutcomeBox: @unchecked Sendable {
    private let lock = NSLock()
    private var record: RollbackRecord?
    private var error: Error?

    func finish(record: RollbackRecord?, error: Error?) {
        lock.lock()
        self.record = record
        self.error = error
        lock.unlock()
    }

    func current() -> (record: RollbackRecord?, error: Error?) {
        lock.lock()
        defer { lock.unlock() }
        return (record, error)
    }
}

@Suite("CLI, batch, and execution refactor", .serialized)
struct CLIBatchExecutionRefactorTests {
    @Test("Concurrent rollback attempts roll back once and refuse the second")
    func concurrentRollbackRunsOnce() throws {
        let tree = try SnapshotTestSupport.makeTree()
        let environment = RollbackTestSupport.environment(
            home: tree.home.path, project: tree.project.path)
        let orphan = tree.home.path + "/.agents/skills/orphan"
        let refs = [SnapshotTestSupport.ref("f-orphan", skill: "orphan", workspace: "user")]
        _ = try RollbackTestSupport.execute(
            RollbackTestSupport.cleanupBatch(refs: refs, path: orphan),
            report: tree.report, environment: environment)

        let entered = DispatchSemaphore(value: 0)
        let release = DispatchSemaphore(value: 0)
        let racingRollback = Rollback(
            environment: environment,
            dateProvider: { Date() },
            beforeLock: {
                entered.signal()
                release.wait()
            })
        let outcome = RollbackOutcomeBox()
        let racing = Thread {
            do {
                outcome.finish(
                    record: try racingRollback.rollback(batchID: "batch-1"), error: nil)
            } catch {
                outcome.finish(record: nil, error: error)
            }
        }
        racing.start()
        #expect(entered.wait(timeout: .now() + 5) == .success)
        do {
            _ = try Rollback(environment: environment).rollback(batchID: "batch-1")
        } catch {
            release.signal()
            throw error
        }
        release.signal()
        let deadline = Date().addingTimeInterval(5)
        var result = outcome.current()
        while result.record == nil && result.error == nil && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.001)
            result = outcome.current()
        }

        guard let error = result.error else {
            Issue.record("expected the second rollback to be refused")
            return
        }
        #expect(error as? RollbackError == .alreadyRolledBack("batch-1"))
        #expect(FileManager.default.fileExists(atPath: orphan + "/SKILL.md"))
        let record = try RollbackTestSupport.persistedRecord(
            batchID: "batch-1", environment: environment)
        #expect(record.batchStatus == .rolledBack)
    }

    @Test("Post-execution evidence failure is typed and carries the persisted record")
    func postExecutionFailureIsTyped() throws {
        let tree = try TempTree()
        let root = try tree.dir("host")
        try tree.file("host/config", contents: "snapshot config")
        let script = try tree.executable(
            "bin/mutate",
            contents: """
                #!/bin/sh
                printf '%s' 'batch config' > "$HOME/host/config"
                mkfifo "$HOME/host/unsupported"
                """)
        let command = BatchCommand(
            argv: [script], displayString: script, owningCLI: .vercel,
            intent: "Create unsupported post-state in isolated fixture", dangerFlags: [],
            warning: nil, captureRoots: [root])
        let environment = ExecutorTestSupport.environment(home: tree.path)

        do {
            _ = try CLIExecutor(environment: environment).execute(
                batch: ExecutorTestSupport.batch(commands: [command]),
                report: ExecutorTestSupport.userReport(home: tree.path))
            Issue.record("expected post-execution capture to fail")
        } catch let error as PostExecutionError {
            #expect(error.record.commands.first?.status == .succeeded)
            #expect(error.record.batchStatus == .failed)
            #expect(error.record.fileEvidenceFailure?.contains("unsupported") == true)
            #expect(error.recordPath == error.record.recordDirectory + "/record.json")
            #expect(FileManager.default.fileExists(atPath: error.recordPath))
            #expect(error.message.contains("post-execution capture/rescan failed"))
        }
    }
}
