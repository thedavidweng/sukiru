import Foundation
import Testing

@testable import SukiruCore

@Suite("Agent storage")
struct AgentStorageTests {
    private let content = String(repeating: "{\"message\":\"private test data\"}\n", count: 8192)
    private let old = Date(timeIntervalSince1970: 1_700_000_000)

    private func cold(_ tree: TempTree, _ path: String) throws -> String {
        let file = try tree.file(path)
        try Data(content.utf8).write(to: URL(fileURLWithPath: file), options: .atomic)
        try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: file)
        return file
    }

    @Test("Preview is passive and only supported history can be selected")
    func boundaries() throws {
        let tree = try TempTree()
        let source = try cold(tree, ".factory/sessions/a.jsonl")
        _ = try cold(tree, ".factory/sessions/private.sqlite")
        _ = try cold(tree, ".factory/logs/droid-log-single.log")
        _ = try cold(tree, ".codex/sessions/a.jsonl")
        _ = try cold(tree, ".grok/sessions/b.jsonl")
        try tree.file(".factory/sessions/new.jsonl", contents: content)
        let external = try cold(tree, "other/outside.jsonl")
        try FileManager.default.createSymbolicLink(
            atPath: tree.path + "/.factory/sessions/link.jsonl", withDestinationPath: external)
        try FileManager.default.linkItem(
            atPath: external, toPath: tree.path + "/.factory/sessions/hard.jsonl")
        try FileManager.default.createSymbolicLink(
            atPath: tree.path + "/.claude", withDestinationPath: tree.path + "/other")
        _ = try cold(tree, "other/projects/c.jsonl")
        let env = ["SUKIRU_HOME": tree.path, "PATH": "/usr/bin:/bin"]
        let preview = try CLIRunner.run(
            ["storage", "--compress", "--dry-run", "--json"], environment: env)
        #expect(preview.exitCode == 0)
        let rows = try #require(
            try JSONSerialization.jsonObject(with: preview.stdout) as? [[String: Any]])
        #expect(rows.compactMap { $0["host"] as? String } == ["droid", "grok"])
        #expect(rows.compactMap { $0["files"] as? Int } == [1, 1])
        #expect(!preview.stdout.contains(Data(tree.path.utf8)))
        let denied = try CLIRunner.run(["storage", "--compress", "--yes"], environment: env)
        #expect(denied.exitCode != 0)
        #expect(try String(contentsOfFile: source, encoding: .utf8) == content)
        #expect(!FileManager.default.fileExists(atPath: tree.path + "/Library"))
    }

    @Test("Compress, read, rescan and append with the real system tool")
    func roundTrip() throws {
        let tree = try TempTree()
        let path = try cold(tree, ".factory/logs/droid-log-single.log.2025-01-01")
        let file = URL(fileURLWithPath: path)
        let env = ["SUKIRU_HOME": tree.path, "PATH": "/usr/bin:/bin"]
        let args = [
            "storage", "--host", "droid", "--compress", "--confirm-dangerous", "--yes", "--json"
        ]
        let result = try CLIRunner.run(args, environment: env)
        #expect(result.exitCode == 0)
        let rows = try #require(
            try JSONSerialization.jsonObject(with: result.stdout) as? [[String: Any]])
        #expect(rows.first?["compressed"] as? Int == 1)
        #expect((rows.first?["savedBytes"] as? Int ?? 0) > 0)
        #expect(try String(contentsOf: file, encoding: .utf8) == content)
        #expect(
            try file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
                == old)
        let second = try CLIRunner.run(args, environment: env)
        #expect(try JSONDecoder().decode([JSONValue].self, from: second.stdout).isEmpty)
        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data("next".utf8))
        try handle.close()
        #expect(try String(contentsOf: file, encoding: .utf8) == content + "next")
    }

    @Test("Stale selections and open sessions are skipped")
    func revalidation() throws {
        let tree = try TempTree()
        let first = try cold(tree, ".factory/sessions/a.jsonl")
        let second = try cold(tree, ".factory/sessions/b.jsonl")
        let storage = try AgentStorage(
            environment: ExecutorTestSupport.environment(home: tree.path))
        #expect(try storage.report().first?.files == 2)
        try "changed".write(toFile: first, atomically: true, encoding: .utf8)
        let handle = try FileHandle(forReadingFrom: URL(fileURLWithPath: second))
        defer { try? handle.close() }
        #expect(try storage.report(compress: true).first?.compressed == 0)
        #expect(try String(contentsOfFile: first, encoding: .utf8) == "changed")
    }
}
