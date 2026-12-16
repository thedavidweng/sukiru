import Foundation
import SukiruCore
import Testing

extension McpCLIIntegrationTests {
    private struct LeftoverFixture {
        let env: [String: String]
        let claude: String
        let copilot: String
        let codex: String
        let claudeOriginal: String
        let copilotOriginal: String
        let codexOriginal: String
    }

    private func leftoverFixture(_ tree: TempTree) throws -> LeftoverFixture {
        let home = try tree.dir("home")
        let claudeOriginal = """
            {
              "mcpServers": {
                "x": {"command": "/bin/sh"}
              },
              "unrelated": { "keep": [1, 2] }
            }
            """
        let copilotOriginal = claudeOriginal
        let codexOriginal = """
            model = "x"
            [mcp_servers.x]
            command = "/bin/sh"
            [mcp_servers.other]
            command = "/bin/sh"
            """
        let claude = try tree.file(
            "home/Library/Application Support/Claude/claude_desktop_config.json",
            contents: claudeOriginal)
        let copilot = try tree.file(
            "home/.copilot/mcp-config.json", contents: copilotOriginal)
        let codex = try tree.file("home/.codex/config.toml", contents: codexOriginal)
        try tree.executable("home/.local/bin/codex", contents: "#!/bin/sh\n")
        return LeftoverFixture(
            env: CLIRunner.fixtureEnvironment(home: home, path: "/usr/bin:/bin"), claude: claude,
            copilot: copilot, codex: codex, claudeOriginal: claudeOriginal,
            copilotOriginal: copilotOriginal, codexOriginal: codexOriginal)
    }

    @Test("leftover rows and doctor findings name removal as the repair")
    func leftoverRowsAndDoctorFindings() throws {
        let tree = try TempTree()
        let fixture = try leftoverFixture(tree)

        let textList = try CLIRunner.run(["mcp", "list"], environment: fixture.env, json: false)
        #expect(String(bytes: textList.stdout, encoding: .utf8)?.contains("not installed") == true)
        let list = try CLIRunner.run(["mcp", "list", "--json"], environment: fixture.env)
        let rows = try #require(
            try JSONSerialization.jsonObject(with: list.stdout) as? [[String: Any]])
        let xRows = rows.filter { $0["name"] as? String == "x" }
        #expect(xRows.count == 3)
        #expect(
            xRows.first { $0["host"] as? String == "claude-desktop" }?["installed"] as? Bool
                == false)
        #expect(
            xRows.first { $0["host"] as? String == "github-copilot" }?["installed"] as? Bool
                == false)
        #expect(xRows.first { $0["host"] as? String == "codex" }?["installed"] as? Bool == true)

        let report = try CLIRunner.run(["doctor", "--mcp", "--json"], environment: fixture.env)
        let entries = try #require(
            try JSONSerialization.jsonObject(with: report.stdout) as? [[String: Any]])
        #expect(entries.count == 2)
        #expect(
            entries.compactMap { $0["reason"] as? String }.sorted() == [
                "Claude Desktop is not installed; this MCP entry is a leftover",
                "GitHub Copilot is not installed; this MCP entry is a leftover"
            ])
        #expect(
            entries.allSatisfy {
                ($0["repair"] as? [String: Any])?["action"] as? String == "remove-extension"
            })
    }

    @Test("doctor --fix without --yes previews the batch and changes nothing")
    func doctorFixPreview() throws {
        let tree = try TempTree()
        let fixture = try leftoverFixture(tree)

        let result = try CLIRunner.run(
            ["doctor", "--mcp", "--fix"], environment: fixture.env, json: false)
        #expect(result.exitCode == 0)
        let text = String(bytes: result.stdout, encoding: .utf8) ?? ""
        #expect(text.contains("[remove]"))
        #expect(text.contains("Command Batch"))
        #expect(text.contains("Review the plan, then re-run with --yes to execute."))
        #expect(!String(bytes: result.stderr, encoding: .utf8)!.contains("Review --dry-run"))
        #expect(try read(fixture.claude) == fixture.claudeOriginal)
        #expect(try read(fixture.copilot) == fixture.copilotOriginal)
        #expect(try read(fixture.codex) == fixture.codexOriginal)
    }

    @Test("magpie leftover hints name the target agent and are probed once per plan")
    func magpieLeftoverHints() throws {
        let tree = try TempTree()
        let fixture = try leftoverFixture(tree)
        let log = tree.path + "/magpie.log"
        try tree.executable(
            "bin/magpie",
            contents: """
                #!/bin/sh
                echo "$*" >> '\(log)'
                if [ "$*" = "library" ]; then
                  printf '%s\n' 'MCP servers'
                  printf '  x /Applications/magpie.app/Contents/MacOS/magpie mcp memory → agy, antigravity, claude,'
                  printf ' claude-desktop (not installed here), codex, copilot, cursor, devin, droid,'
                  printf ' grok, hermes (not installed here), mimocode, omp, opencode, workbuddy, zcode, zed\n'
                  printf '%s\n' '  in your agents, not in the library: cua-driver (claude, codex, cursor, droid)'
                  exit 0
                fi
                exit 1
                """)
        var env = fixture.env
        env["PATH"] = tree.path + "/bin:/usr/bin:/bin"

        let result = try CLIRunner.run(["mcp", "remove", "x"], environment: env, json: false)
        #expect(result.exitCode == 0, "\(String(bytes: result.stderr, encoding: .utf8)!)")
        let text = String(bytes: result.stdout, encoding: .utf8) ?? ""
        // The same batch also removes x from Claude Desktop and Codex, so neither is
        // advised as a remaining magpie target.
        let remaining =
            "agy,antigravity,claude,cursor,devin,droid,grok,mimocode,omp,opencode,"
            + "workbuddy,zcode,zed"
        #expect(text.contains("magpie writes x to GitHub Copilot on every sync"))
        #expect(text.contains("magpie library mcp agents x \(remaining)"))
        #expect(!text.contains("magpie writes x to Claude Desktop"))
        #expect(!text.contains("magpie library mcp off x"))
        #expect(try String(contentsOfFile: log, encoding: .utf8) == "library\n")
    }

    @Test("doctor --fix removes only leftovers and rollback restores their bytes")
    func doctorCleansLeftovers() throws {
        let tree = try TempTree()
        let fixture = try leftoverFixture(tree)

        let fixed = try CLIRunner.run(
            ["doctor", "--mcp", "--fix", "--yes"], environment: fixture.env)
        #expect(fixed.exitCode == 0, "\(String(bytes: fixed.stderr, encoding: .utf8)!)")
        for (path, original) in [
            (fixture.claude, fixture.claudeOriginal), (fixture.copilot, fixture.copilotOriginal)
        ] {
            let edited = try read(path)
            let root = try #require(
                try JSONSerialization.jsonObject(with: Data(edited.utf8)) as? [String: Any])
            let servers = try #require(root["mcpServers"] as? [String: Any])
            #expect(servers["x"] == nil)
            #expect(edited.contains(#""unrelated": { "keep": [1, 2] }"#))
            #expect(edited != original)
        }
        #expect(try read(fixture.codex) == fixture.codexOriginal)

        let record = try #require(try fixed.jsonObject())
        let diff = try #require(record["diff"] as? [String: Any])
        #expect((diff["entries"] as? [Any])?.isEmpty == true)
        #expect((diff["summary"] as? [String])?.first?.hasPrefix("No changes:") == true)
        let batch = try #require(record["batchID"] as? String)
        let rollback = try CLIRunner.run(
            ["rollback", "--batch", batch, "--yes"], environment: fixture.env)
        #expect(rollback.exitCode == 0)
        #expect(try read(fixture.claude) == fixture.claudeOriginal)
        #expect(try read(fixture.copilot) == fixture.copilotOriginal)
        #expect(try read(fixture.codex) == fixture.codexOriginal)
    }

    @Test("switches skip leftovers with cleanup directions and still change installed hosts")
    func switchesSkipLeftovers() throws {
        let tree = try TempTree()
        let fixture = try leftoverFixture(tree)
        let line =
            "claude-desktop/x: Claude Desktop is not installed. "
            + "Run sukiru doctor --mcp --fix to clean up leftovers."

        let onlySkipped = try CLIRunner.run(
            ["mcp", "disable", "x", "--host", "claude-desktop", "--yes"],
            environment: fixture.env, json: false)
        #expect(onlySkipped.exitCode == 0)
        #expect(String(bytes: onlySkipped.stdout, encoding: .utf8)?.contains(line) == true)
        #expect(try read(fixture.claude) == fixture.claudeOriginal)

        let disable = try CLIRunner.run(
            ["mcp", "disable", "--match", "x", "--yes"], environment: fixture.env, json: false)
        #expect(disable.exitCode == 0, "\(String(bytes: disable.stderr, encoding: .utf8)!)")
        let text = String(bytes: disable.stdout, encoding: .utf8) ?? ""
        #expect(text.contains(line))
        #expect(
            text.contains(
                "github-copilot/x: GitHub Copilot is not installed. "
                    + "Run sukiru doctor --mcp --fix to clean up leftovers."))
        #expect(try read(fixture.claude) == fixture.claudeOriginal)
        #expect(try read(fixture.copilot) == fixture.copilotOriginal)
        #expect(try read(fixture.codex).contains("enabled = false"))
    }
}
