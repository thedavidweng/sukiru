import Foundation
import SukiruCore
import Testing

extension HookCLIIntegrationTests {
    @Test("Claude Desktop MCP servers are read and removed by file edit only")
    func claudeDesktopMCP() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        let config = try tree.file(
            "home/Library/Application Support/Claude/claude_desktop_config.json",
            contents: """
                {"mcpServers":{
                  "drop":{"command":"npx"},
                  "keep":{"command":"uv","args":["run","server"]}
                }}
                """)
        try tree.dir("home/Applications/Claude.app")
        let env = CLIRunner.fixtureEnvironment(home: home, path: "/usr/bin:/bin")

        let scan = try CLIRunner.run(["scan", "--json"], environment: env)
        let items =
            try JSONDecoder().decode(ScanReport.self, from: scan.stdout).extensionInventory?
            .extensions.filter { $0.host == .claudeDesktop } ?? []
        #expect(items.count == 2)
        #expect(items.allSatisfy { $0.enabled == nil })
        #expect(items.first { $0.name == "keep" }?.detail == "uv run server")

        let disable = try run(
            [("disable", { $0.host == .claudeDesktop && $0.name == "keep" })],
            tree: tree, env: env, execute: false
        ).plan
        #expect(disable.batch.commands.isEmpty)
        #expect(disable.instructions.count == 1)
        #expect(disable.instructions[0].hasSuffix("No on/off switch. Remove the server instead."))

        _ = try run(
            [("remove", { $0.host == .claudeDesktop && $0.name == "drop" })], tree: tree, env: env)
        let claudeRoot = try #require(
            try JSONSerialization.jsonObject(with: Data(read(config).utf8))
                as? [String: [String: [String: Any]]])
        let servers = try #require(claudeRoot["mcpServers"])
        #expect(servers["drop"] == nil)
        #expect(servers["keep"] != nil)
    }

    @Test("A missing host never routes an MCP switch through a stale CLI")
    func missingHostSkipsStaleMCPCLI() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        let log = tree.path + "/cursor-agent.log"
        try tree.executable(
            "bin/cursor-agent",
            contents: """
                #!/bin/sh
                echo "$*" >> '\(log)'
                printf 'disable\\n'
                """)
        try tree.file(
            "home/.cursor/mcp.json",
            contents: #"{"mcpServers":{"rea":{"command":"npx"}}}"#)
        let env = CLIRunner.fixtureEnvironment(home: home, path: tree.path + "/bin:/usr/bin:/bin")

        let plan = try run(
            [("disable", { $0.host == .cursor && $0.name == "rea" })],
            tree: tree, env: env, execute: false
        ).plan
        #expect(plan.batch.commands.isEmpty)
        #expect(plan.instructions.count == 1)
        #expect(plan.instructions[0].contains("not installed"))
        #expect(!FileManager.default.fileExists(atPath: log))
    }

    @Test("Copilot MCP reads disabledMcpServers and edits settings.json without the CLI")
    func copilotMCPFileEdits() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        let config = try tree.file(
            "home/.copilot/mcp-config.json",
            contents: """
                {"mcpServers":{
                  "drop":{"command":"npx","tools":["*"]},
                  "off":{"command":"npx","tools":["*"]},
                  "on":{"command":"npx","tools":["*"]}
                }}
                """)
        let settings = try tree.file(
            "home/.copilot/settings.json",
            contents: "{\n  \"disabledMcpServers\": [\"off\"]\n}\n")
        try tree.dir("home/.vscode/extensions/github.copilot-chat-1.0.0")
        let env = CLIRunner.fixtureEnvironment(home: home, path: "/usr/bin:/bin")

        let scan = try CLIRunner.run(["scan", "--json"], environment: env)
        let items =
            try JSONDecoder().decode(ScanReport.self, from: scan.stdout).extensionInventory?
            .extensions.filter { $0.host == .copilot } ?? []
        #expect(items.count == 3)
        #expect(items.first { $0.name == "on" }?.enabled == true)
        #expect(items.first { $0.name == "off" }?.enabled == false)

        _ = try run(
            [
                ("disable", { $0.host == .copilot && $0.name == "on" }),
                ("enable", { $0.host == .copilot && $0.name == "off" }),
                ("remove", { $0.host == .copilot && $0.name == "drop" })
            ], tree: tree, env: env)
        let settingsRoot = try #require(
            try JSONSerialization.jsonObject(with: Data(read(settings).utf8))
                as? [String: [String]])
        #expect(settingsRoot["disabledMcpServers"] == ["on"])
        let configRoot = try #require(
            try JSONSerialization.jsonObject(with: Data(read(config).utf8))
                as? [String: [String: [String: Any]]])
        let servers = try #require(configRoot["mcpServers"])
        #expect(servers["drop"] == nil)
        #expect(servers.count == 2)
    }

    @Test("Copilot MCP uses the copilot CLI when its mcp help lists the verb")
    func copilotMCPNativeCommand() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        let log = tree.path + "/copilot.log"
        try tree.executable(
            "bin/copilot",
            contents: """
                #!/bin/sh
                if [ "$*" = "mcp --help" ]; then
                  printf 'add\\nlist\\nget\\nenable\\ndisable\\nremove\\n'
                else
                  echo "$*" >> '\(log)'
                fi
                """)
        try tree.file(
            "home/.copilot/mcp-config.json",
            contents: #"{"mcpServers":{"rea":{"command":"npx","tools":["*"]}}}"#)
        let env = CLIRunner.fixtureEnvironment(home: home, path: tree.path + "/bin:/usr/bin:/bin")

        let plan = try run(
            [("disable", { $0.host == .copilot && $0.name == "rea" })], tree: tree, env: env
        ).plan
        #expect(plan.batch.commands.map(\.argv) == [["copilot", "mcp", "disable", "rea"]])
        #expect(plan.batch.commands.first?.owningCLI == .copilot)
        #expect(try read(log) == "mcp disable rea\n")
    }

    @Test("Zed context_servers are read through JSONC and every change is instructions")
    func zedMCPReadOnly() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        let original = """
            {
              // Zed settings allow comments.
              "context_servers": {
                "postgres": {
                  "command": "npx",
                  "args": ["-y", "@modelcontextprotocol/server-postgres"],
                },
                "remote": { "url": "https://example.com/mcp" },
              },
            }
            """
        let config = try tree.file("home/.config/zed/settings.json", contents: original)
        let env = CLIRunner.fixtureEnvironment(home: home, path: "/usr/bin:/bin")

        let scan = try CLIRunner.run(["scan", "--json"], environment: env)
        let items =
            try JSONDecoder().decode(ScanReport.self, from: scan.stdout).extensionInventory?
            .extensions.filter { $0.host == .zed } ?? []
        #expect(items.count == 2)
        #expect(items.first { $0.name == "remote" }?.detail == "https://example.com/mcp")

        let doctor = try CLIRunner.run(["doctor", "--mcp", "--json"], environment: env)
        let findings = try #require(
            try JSONSerialization.jsonObject(with: doctor.stdout) as? [[String: Any]])
        #expect(findings.count == 2)
        #expect(findings.allSatisfy { $0["repair"] == nil || $0["repair"] is NSNull })
        #expect(
            findings.allSatisfy {
                ($0["reason"] as? String)?.contains("this MCP entry is a leftover") == true
            })

        for action in ["disable", "enable", "remove"] {
            let plan = try run(
                [(action, { $0.host == .zed && $0.name == "postgres" })],
                tree: tree, env: env, execute: false
            ).plan
            #expect(plan.batch.commands.isEmpty)
            #expect(plan.instructions.count == 1)
            #expect(plan.instructions[0].hasSuffix("Edit context_servers in Zed settings."))
        }
        #expect(try read(config) == original)
    }

    @Test("Amp MCP servers use the literal amp.mcpServers key and are remove-only")
    func ampMCPRemoveOnly() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        let config = try tree.file(
            "home/.config/amp/settings.json",
            contents: """
                {
                  "amp.notifications.enabled": true,
                  "amp.mcpServers": {
                    "drop": { "command": "npx" },
                    "keep": { "url": "https://example.com/mcp" }
                  }
                }
                """)
        try tree.executable("home/.local/bin/amp", contents: "#!/bin/sh\n")
        let env = CLIRunner.fixtureEnvironment(home: home, path: "/usr/bin:/bin")

        let scan = try CLIRunner.run(["scan", "--json"], environment: env)
        let items =
            try JSONDecoder().decode(ScanReport.self, from: scan.stdout).extensionInventory?
            .extensions.filter { $0.host == .amp && $0.category == .mcpServer } ?? []
        #expect(items.count == 2)
        #expect(items.first { $0.name == "keep" }?.detail == "https://example.com/mcp")

        let disable = try run(
            [("disable", { $0.host == .amp && $0.name == "keep" })],
            tree: tree, env: env, execute: false
        ).plan
        #expect(disable.batch.commands.isEmpty)
        #expect(disable.instructions.count == 1)
        #expect(disable.instructions[0].hasSuffix("No on/off switch. Remove the server instead."))

        _ = try run(
            [("remove", { $0.host == .amp && $0.name == "drop" })], tree: tree, env: env)
        let root = try #require(
            try JSONSerialization.jsonObject(with: Data(read(config).utf8)) as? [String: Any])
        let servers = try #require(root["amp.mcpServers"] as? [String: [String: Any]])
        #expect(servers["drop"] == nil)
        #expect(servers["keep"] != nil)
        #expect(root["amp.notifications.enabled"] as? Bool == true)
        #expect(root["amp"] == nil)
    }
}
