import Foundation
import Testing

@testable import SukiruCore

@Suite("Agent doctor")
struct DoctorTests {
    @Test("Repair only literal missing targets and restore both files from the batch")
    func repair() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        let env = ["SUKIRU_HOME": home, "HOME": home, "PATH": "/usr/bin:/bin"]
        let servers = serverConfig(home)
        let hooks = """
            {"hooks":{"Stop":[{"hooks":[
              {"type":"command","command":"/bin/sh '\(home)/missing script'"},
              {"type":"command","command":"echo $HOME"},
              {"type":"command","command":"/bin/sh -c 'missing-tool sync 2>/dev/null || true'"}
            ]}]}}
            """
        try tree.file("home/.claude/settings.json", contents: hooks)
        try tree.file("home/.cursor/mcp.json", contents: servers)
        func read(_ path: String) throws -> String {
            try String(contentsOfFile: home + path, encoding: .utf8)
        }
        let report = try CLIRunner.run(["doctor", "--mcp", "--json"], environment: env)
        let entries = try #require(
            try JSONSerialization.jsonObject(with: report.stdout) as? [[String: Any]])
        #expect(entries.compactMap { $0["entry"] as? String }.sorted() == ["bad", "local"])
        #expect(String(bytes: report.stdout, encoding: .utf8)?.contains("private-value") == false)
        let review = try CLIRunner.run(["doctor", "--hooks"], environment: env)
        #expect(
            String(bytes: review.stdout, encoding: .utf8)?.contains("Shell command missing-tool")
                == true)
        let preview = try CLIRunner.run(["doctor", "--fix", "--dry-run"], environment: env)
        #expect(preview.exitCode == 0)
        #expect(try read("/.claude/settings.json") == hooks)
        #expect(try read("/.cursor/mcp.json") == servers)
        let result = try CLIRunner.run(
            ["doctor", "--fix", "--yes", "--confirm-dangerous", "--json"], environment: env)
        let record = try #require(try result.jsonObject())
        let batch = try #require(record["batchID"] as? String)
        let after = try read("/.cursor/mcp.json")
        #expect(!after.contains("private-value"))
        #expect(
            after.contains("unknown-on-path") && after.contains("remote")
                && after.contains("dynamic"))
        let remaining = try read("/.claude/settings.json")
        #expect(!remaining.contains("missing script") && remaining.contains("echo"))
        let undo = try CLIRunner.run(["rollback", "--batch", batch, "--yes"], environment: env)
        #expect(undo.exitCode == 0)
        #expect(try read("/.claude/settings.json") == hooks)
        #expect(try read("/.cursor/mcp.json") == servers)
    }

    @Test("Codex trust indices are review-only")
    func trust() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        try tree.file(
            "home/.codex/hooks.json",
            contents: """
                {"hooks":{"PreToolUse":[{"hooks":[{"type":"command","command":"/bin/true"}]}]}}
                """)
        try tree.file(
            "home/.codex/config.toml",
            contents: """
                [hooks.state."\(home)/.codex/hooks.json:pre_tool_use:0:0"]
                trusted_hash = "a"
                [hooks.state."\(home)/.codex/hooks.json:pre_tool_use:0:1"]
                trusted_hash = "b"
                """)
        let doctor = AgentDoctor(
            environment: SukiruEnvironment(
                reader: DictionaryEnvironmentReader(["SUKIRU_HOME": home])))
        let findings = doctor.inspect(HookInventory(hooks: [], issues: []))
        #expect(findings.count == 1)
        #expect(findings.first?.entry.hasSuffix(":0:1") == true)
        #expect(findings.first?.repair == nil)
    }
    private func serverConfig(_ home: String) -> String {
        """
        {"mcpServers":{
          "bad":{"command":"\(home)/missing","args":["private-value"]},
          "local":{"command":"unknown-on-path"},
          "remote":{"url":"https://example.org"},
          "dynamic":{"command":"/opt/${VERSION}/server"}
        }}
        """
    }
}
