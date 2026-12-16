import Foundation
import SukiruCore
import Testing

@Suite("sukiru mcp CLI", .serialized)
struct McpCLIIntegrationTests {
    private static let files: [String: String] = [
        "home/.gemini/config/mcp_config.json": """
        {"mcpServers":{"rex":{"url":"https://example.com/rex/community-mcp"},
        "other":{"command":"npx"}}}
        """,
        "home/.codex/config.toml": """
        model = "x"
        [mcp_servers.rex]
        url = "https://example.com/rex/community-mcp"
        [mcp_servers.other]
        command = "npx"
        """,
        "home/.cursor/mcp.json": """
        {"mcpServers":{"rex":{"url":"https://example.com/rex/community-mcp"},
        "other":{"command":"npx"}}}
        """,
        "home/.claude.json": """
        {"mcpServers":{"rex":{"url":"https://example.com/rex/community-mcp"},
        "other":{"command":"npx"}}}
        """
    ]

    private func fixture(_ tree: TempTree) throws -> (home: String, originals: [String: String]) {
        let home = try tree.dir("home")
        var originals: [String: String] = [:]
        for (relative, contents) in Self.files {
            originals[try tree.file(relative, contents: contents)] = contents
        }
        for command in ["agy", "agent", "claude", "codex"] {
            try tree.executable("home/.local/bin/" + command, contents: "#!/bin/sh\n")
        }
        return (home, originals)
    }

    func read(_ path: String) throws -> String {
        try String(contentsOfFile: path, encoding: .utf8)
    }

    @Test("disable --match switches every switchable host and rollback restores bytes")
    func disableAcrossHosts() throws {
        let tree = try TempTree()
        let (home, originals) = try fixture(tree)
        let log = tree.path + "/cursor-agent.log"
        try tree.executable(
            "bin/cursor-agent",
            contents: """
                #!/bin/sh
                case "$*" in *--help*)
                  printf 'disable <name>\\n  enable\\n' ;;
                *) echo "$*" >> '\(log)' ;; esac
                """)
        let env = CLIRunner.fixtureEnvironment(home: home, path: tree.path + "/bin:/usr/bin:/bin")

        let preview = try CLIRunner.run(
            ["mcp", "disable", "--match", "community-mcp"], environment: env, json: false)
        #expect(preview.exitCode == 0)
        let previewText = String(bytes: preview.stdout, encoding: .utf8) ?? ""
        #expect(previewText.contains("claude has no documented user-scope MCP switch"))
        for path in originals.keys {
            #expect(try read(path) == originals[path])
        }

        let result = try CLIRunner.run(
            ["mcp", "disable", "--match", "community-mcp", "--yes"], environment: env,
            json: false)
        #expect(result.exitCode == 0, "\(String(bytes: result.stderr, encoding: .utf8)!)")
        let text = String(bytes: result.stdout, encoding: .utf8) ?? ""
        #expect(text.contains("claude has no documented user-scope MCP switch"))
        #expect(text.contains("sukiru mcp remove"))

        try verifyDisabled(home: home, log: log, originals: originals)

        let batchLine = try #require(
            text.split(separator: "\n").first { $0.hasPrefix("Batch ") })
        let batchID = batchLine.dropFirst("Batch ".count)
            .prefix(while: { $0.isHexDigit || $0 == "-" })
        let rollback = try CLIRunner.run(
            ["rollback", "--yes", "--batch", String(batchID)], environment: env)
        #expect(rollback.exitCode == 0, "\(String(bytes: rollback.stderr, encoding: .utf8)!)")
        for (path, contents) in originals {
            #expect(try read(path) == contents)
        }
    }

    @Test("list filters by host and match, and an unmatched change exits non-zero")
    func listAndEmptySelection() throws {
        let tree = try TempTree()
        let (home, _) = try fixture(tree)
        let env = CLIRunner.fixtureEnvironment(home: home, path: "/usr/bin:/bin")

        let list = try CLIRunner.run(["mcp", "list"], environment: env, json: false)
        #expect(list.exitCode == 0)
        let text = String(bytes: list.stdout, encoding: .utf8) ?? ""
        #expect(text.contains("antigravity"))
        #expect(text.contains("claude-code"))
        #expect(text.contains("community-mcp"))

        let filtered = try CLIRunner.run(
            ["mcp", "list", "--host", "codex", "--json"], environment: env)
        let rows = try #require(
            try JSONSerialization.jsonObject(with: filtered.stdout) as? [[String: Any]])
        #expect(rows.count == 2)
        #expect(rows.allSatisfy { $0["host"] as? String == "codex" })

        let missing = try CLIRunner.run(
            ["mcp", "disable", "--match", "no-such-server", "--yes"], environment: env)
        #expect(missing.exitCode != 0)

        let bare = try CLIRunner.run(["mcp", "disable", "--yes"], environment: env)
        #expect(bare.exitCode == 64)
    }

    @Test("servers already in the target state are skipped")
    func skipAlreadyDisabled() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        try tree.file(
            "home/.gemini/config/mcp_config.json",
            contents: #"{"mcpServers":{"rex":{"command":"npx","disabled":true}}}"#)
        try tree.executable("home/.local/bin/agy", contents: "#!/bin/sh\n")
        let env = CLIRunner.fixtureEnvironment(home: home, path: "/usr/bin:/bin")

        let result = try CLIRunner.run(
            ["mcp", "disable", "rex", "--yes"], environment: env, json: false)
        #expect(result.exitCode == 0)
        #expect(String(bytes: result.stdout, encoding: .utf8)?.contains("already") == true)
    }

    @Test("magpie-owned servers carry the library warning, others do not")
    func magpieWarning() throws {
        let tree = try TempTree()
        let (home, _) = try fixture(tree)
        try tree.executable(
            "bin/magpie",
            contents: """
                #!/bin/sh
                if [ "$*" = "library" ]; then
                  printf '%s\n' 'MCP servers' '  rex /magpie mcp memory → codex'
                  exit 0
                fi
                exit 1
                """)
        let env = CLIRunner.fixtureEnvironment(home: home, path: tree.path + "/bin:/usr/bin:/bin")

        let result = try CLIRunner.run(
            ["mcp", "disable", "--match", "community-mcp"], environment: env, json: false)
        #expect(result.exitCode == 0)
        let text = String(bytes: result.stdout, encoding: .utf8) ?? ""
        #expect(text.contains("rex comes from the magpie library"))
        #expect(text.contains("magpie library mcp off rex"))

        // A server magpie does not own gets no warning.
        let other = try CLIRunner.run(
            ["mcp", "disable", "other", "--host", "codex"], environment: env, json: false)
        let otherText = String(bytes: other.stdout, encoding: .utf8) ?? ""
        #expect(!otherText.contains("magpie library"))
    }

    /// Every switchable host off, every other byte untouched.
    private func verifyDisabled(home: String, log: String, originals: [String: String]) throws {
        let gemini = try #require(
            try JSONSerialization.jsonObject(
                with: Data(try read(home + "/.gemini/config/mcp_config.json").utf8))
                as? [String: [String: [String: Any]]])
        #expect(gemini["mcpServers"]?["rex"]?["disabled"] as? Bool == true)
        #expect(gemini["mcpServers"]?["other"]?["disabled"] == nil)
        #expect(try read(home + "/.codex/config.toml").contains("enabled = false"))
        #expect(try read(log) == "mcp disable rex\n")
        // Claude Code and the untouched cursor server keep their bytes.
        #expect(try read(home + "/.claude.json") == originals[home + "/.claude.json"])
        let cursor = try #require(
            try JSONSerialization.jsonObject(
                with: Data(try read(home + "/.cursor/mcp.json").utf8))
                as? [String: [String: [String: Any]]])
        #expect(cursor["mcpServers"]?["rex"] != nil)
    }
}
