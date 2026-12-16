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
        try tree.executable("home/.local/bin/agent", contents: "#!/bin/sh\n")
        func read(_ path: String) throws -> String {
            try String(contentsOfFile: home + path, encoding: .utf8)
        }
        let report = try CLIRunner.run(["doctor", "--mcp", "--json"], environment: env)
        let entries = try #require(
            try JSONSerialization.jsonObject(with: report.stdout) as? [[String: Any]])
        // "dynamic" expands ${VERSION} at runtime, so doctor lists it for review only.
        #expect(
            entries.compactMap { $0["entry"] as? String }.sorted() == ["bad", "dynamic", "local"])
        #expect(entries.first { $0["entry"] as? String == "dynamic" }?["repair"] == nil)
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

extension DoctorTests {
    @Test("Gemini hook and MCP removals in one settings file apply and roll back together")
    func sharedGeminiFile() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        let env = ["SUKIRU_HOME": home, "HOME": home, "PATH": "/usr/bin:/bin"]
        let settings = """
            {"hooks":{"AfterTool":[{"hooks":[
              {"type":"command","command":"\(home)/missing-hook"},
              {"type":"command","command":"/bin/sh"}
            ]}]},
             "mcpServers":{
              "bad":{"command":"\(home)/missing-server"},
              "keep":{"command":"/bin/sh"}
            }}
            """
        try tree.file("home/.gemini/settings.json", contents: settings)
        try tree.executable("home/.local/bin/gemini", contents: "#!/bin/sh\n")
        let preview = try CLIRunner.run(["doctor", "--fix", "--dry-run"], environment: env)
        #expect(preview.exitCode == 0)
        let result = try CLIRunner.run(
            ["doctor", "--fix", "--yes", "--confirm-dangerous", "--json"], environment: env)
        #expect(result.exitCode == 0)
        let after = try String(contentsOfFile: home + "/.gemini/settings.json", encoding: .utf8)
        #expect(!after.contains("missing-hook") && !after.contains("missing-server"))
        let parsed = try #require(
            try JSONSerialization.jsonObject(with: Data(after.utf8)) as? [String: Any])
        let hooks = try #require(
            (parsed["hooks"] as? [String: Any])?["AfterTool"] as? [[String: Any]])
        let handlers = hooks.flatMap { $0["hooks"] as? [[String: Any]] ?? [] }
        #expect(handlers.compactMap { $0["command"] as? String } == ["/bin/sh"])
        let servers = try #require(parsed["mcpServers"] as? [String: Any])
        #expect(servers.keys.sorted() == ["keep"])
        let record = try #require(try result.jsonObject())
        let batch = try #require(record["batchID"] as? String)
        let undo = try CLIRunner.run(["rollback", "--batch", batch, "--yes"], environment: env)
        #expect(undo.exitCode == 0)
        #expect(
            try String(contentsOfFile: home + "/.gemini/settings.json", encoding: .utf8) == settings
        )
    }

    @Test("Review-only MCP findings: shell wrappers, odd command types, suspicious paths")
    func reviewOnlyMCP() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        let env = ["SUKIRU_HOME": home, "HOME": home, "PATH": "/usr/bin:/bin"]
        let servers = """
            {"mcpServers":{
              "wrapped":{"command":"/bin/sh","args":["-c","/missing/server --flag"]},
              "numeric":{"command":42},
              "traversal":{"command":"/opt/../missing/server"}
            }}
            """
        try tree.file("home/.cursor/mcp.json", contents: servers)
        try tree.executable("home/.local/bin/agent", contents: "#!/bin/sh\n")
        let report = try CLIRunner.run(["doctor", "--mcp", "--json"], environment: env)
        let entries = try #require(
            try JSONSerialization.jsonObject(with: report.stdout) as? [[String: Any]])
        #expect(
            entries.compactMap { $0["entry"] as? String }.sorted()
                == ["numeric", "traversal", "wrapped"])
        #expect(entries.allSatisfy { $0["repair"] == nil })
        let fix = try CLIRunner.run(
            ["doctor", "--fix", "--yes", "--confirm-dangerous"], environment: env)
        #expect(fix.exitCode == 0)
        #expect(try String(contentsOfFile: home + "/.cursor/mcp.json", encoding: .utf8) == servers)
    }

    @Test("Indented Codex trust table headers are still reported")
    func indentedTrust() throws {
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
                  [ hooks.state."\(home)/.codex/hooks.json:pre_tool_use:0:1" ]
                  trusted_hash = "b"
                """)
        let doctor = AgentDoctor(
            environment: SukiruEnvironment(
                reader: DictionaryEnvironmentReader(["SUKIRU_HOME": home])))
        let findings = doctor.inspect(HookInventory(hooks: [], issues: []))
        #expect(findings.count == 1)
        #expect(findings.first?.entry.hasSuffix(":0:1") == true)
    }

    @Test("An empty Codex settings object leaves trust entries unmatched")
    func emptyHooks() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        try tree.file("home/.codex/hooks.json", contents: "{}")
        try tree.file(
            "home/.codex/config.toml",
            contents: """
                [ hooks.state."\(home)/.codex/hooks.json:stop:0:0" ]
                trusted_hash = "a"
                """)
        let doctor = AgentDoctor(environment: ExecutorTestSupport.environment(home: home))
        #expect(doctor.inspect(HookInventory(hooks: [], issues: [])).count == 1)
    }

    @Test("Preflight keeps MCP disable when folded into a hook removal")
    func sharedToggle() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        try tree.file(
            "home/.gemini/settings.json",
            contents: """
                {"hooks":{"AfterTool":[{"hooks":[{"type":"command","command":"/bin/sh"}]}]},
                 "mcpServers":{"keep":{"command":"/bin/sh"}}}
                """)
        let environment = ExecutorTestSupport.environment(home: home)
        let report = try ScanEngine(environment: environment).scan(ScanRequest(scope: .user))
        let hooks = try #require(report.hookInventory)
        let extensions = try #require(report.extensionInventory)
        let item = try #require(extensions.extensions.first { $0.name == "keep" })
        let toggle = HookCleanupRequest(action: "disable-extension", extensionID: item.id)
        let plan = try HookCleanupPlanner(environment: environment).plan(
            requests: [
                HookCleanupRequest(hookID: hooks.hooks.first?.id),
                toggle
            ],
            inventory: hooks, extensions: extensions)
        let completed = Set(plan.batch.findingRefs.map(\.findingID))
        #expect(completed.contains(HookCleanupPlanner.reference(for: toggle)))
        #expect(!completed.contains(item.id))
        #expect(plan.batch.commands.count == 1)
        try HookExecutionPreflight.validate(plan.batch, environment: environment)
    }
}

extension DoctorTests {
    @Test("TOML examples stay intact and interpreter arguments retain their boundaries")
    func tomlScripts() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        let example = """
            instructions = '''
            [mcp_servers.example]
            command = "/missing/example"
            '''
            """
        let config = """
            \(example)
            [mcp_servers.script]
            command = "/bin/sh"
            args = [
              '\(home)/missing script', # script
              "--test",
            ]
            """
        try tree.file("home/.codex/config.toml", contents: config)
        try tree.executable("home/.local/bin/codex", contents: "#!/bin/sh\n")
        let environment = ExecutorTestSupport.environment(home: home)
        let inventory = AgentExtensionReader(environment: environment).read()
        let findings = AgentDoctor(environment: environment).inspect(inventory)
        #expect(findings.map(\.entry) == ["script"])
        #expect(findings.first?.repair != nil)
        #expect(throws: HookError.self) {
            try TOMLServerTables.removing(config, name: "example")
        }
        #expect(try TOMLServerTables.removing(config, name: "script") == example)
    }

    @Test("Node may resolve a missing literal entry to an existing JavaScript file")
    func nodeResolution() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        try tree.file("home/tool.js", contents: "")
        try tree.file(
            "home/.cursor/mcp.json",
            contents: """
                {"mcpServers":{"entry":{"command":"node","args":["\(home)/tool"]}}}
                """)
        try tree.executable("home/.local/bin/agent", contents: "#!/bin/sh\n")
        let environment = ExecutorTestSupport.environment(home: home)
        let findings = AgentDoctor(environment: environment).inspect(
            AgentExtensionReader(environment: environment).read())
        #expect(findings.count == 1)
        #expect(findings.first?.repair == nil)
    }

    @Test("Line endings and unsupported later arguments do not hide a literal script")
    func argumentBoundaries() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        let config = """
            [mcp_servers.crlf]
            command = "/bin/sh"
            args = [
              '\(home)/missing'
            ]
            [mcp_servers.partial]
            command = "/bin/sh"
            args = ['\(home)/missing', '''multi
            line''']
            """
        try tree.file(
            "home/.codex/config.toml", contents: config.replacingOccurrences(of: "\n", with: "\r\n")
        )
        try tree.executable("home/.local/bin/codex", contents: "#!/bin/sh\n")
        let environment = ExecutorTestSupport.environment(home: home)
        let findings = AgentDoctor(environment: environment).inspect(
            AgentExtensionReader(environment: environment).read())
        #expect(findings.map(\.entry) == ["crlf", "partial"])
        #expect(findings.allSatisfy { $0.reason.contains(home + "/missing") })
        #expect(findings.compactMap(\.repair).count == 1)
        #expect(findings.last?.repair == nil)
    }

    @Test("Removing a final TOML table preserves CRLF and EOF", arguments: ["", "\r\n"])
    func finalTable(ending: String) throws {
        let prefix = "title = 'test'\r\nvalue = true"
        let text = prefix + "\r\n\r\n[mcp_servers.last]\r\ncommand = '/missing'" + ending
        let edited = try AgentConfigEdit.tomlRemove(server: "last").apply(Data(text.utf8))
        #expect(edited == Data((prefix + ending).utf8))
    }

    @Test("Removing the last YAML server leaves an empty mapping, not null")
    func lastYAMLServer() throws {
        let text =
            "model: x\nmcp_servers:\n  only:\n    command: npx\n    args:\n      - -y\nother: 1\n"
        let edited = try AgentConfigEdit.yamlRemove(keys: ["mcp_servers", "only"])
            .apply(Data(text.utf8))
        #expect(edited == Data("model: x\nmcp_servers: {}\nother: 1\n".utf8))
    }
}
