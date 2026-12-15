import Foundation
import SukiruCore

/// One row of `sukiru mcp list`.
struct MCPServerRow: Encodable {
    let host: String
    let name: String
    let enabled: Bool?
    let endpoint: String?
    let producer: String
    let file: String
}

enum MCPSelection {
    static func host(_ id: String) throws -> ExtensionHost {
        guard
            let host = ExtensionHost.allCases.first(where: {
                $0.agentID == id || $0.rawValue == id
            })
        else { throw CLIUsageError("Unknown Agent Host: \(id)") }
        return host
    }

    static func servers(
        environment: SukiruEnvironment, host: String?, match: String?, name: String? = nil
    ) throws -> [AgentExtension] {
        let selected = try host.map(self.host)
        let needle = match?.lowercased()
        return AgentExtensionReader(environment: environment).read().extensions.filter { item in
            guard item.category == .mcpServer else { return false }
            if let selected, item.host != selected { return false }
            if let name, item.name != name { return false }
            if let needle {
                let text = [item.name, item.detail ?? ""].joined(separator: " ").lowercased()
                guard text.contains(needle) else { return false }
            }
            return true
        }
    }

    static func rows(_ items: [AgentExtension]) -> [MCPServerRow] {
        items.map {
            MCPServerRow(
                host: $0.host.agentID, name: $0.name, enabled: $0.enabled, endpoint: $0.detail,
                producer: $0.producer, file: $0.path)
        }
    }

    static func lines(_ items: [AgentExtension]) -> [String] {
        let rows = items.map { item in
            (
                item.host.agentID, item.name,
                item.enabled.map { $0 ? "on" : "off" } ?? "unknown",
                item.detail ?? "-", item.producer, item.path
            )
        }
        let widths = rows.reduce(into: [0, 0, 0, 0, 0]) { widths, row in
            for (index, value) in [row.0, row.1, row.2, row.3, row.4].enumerated() {
                widths[index] = max(widths[index], value.count)
            }
        }
        return rows.map { row in
            [row.0, row.1, row.2, row.3, row.4].enumerated().map { index, value in
                value.padding(toLength: widths[index], withPad: " ", startingAt: 0)
            }.joined(separator: "  ") + "  " + row.5
        }
    }
}

struct MCPListCommand {
    var host: String?
    var match: String?
    var output: OutputOptions

    func run() throws {
        let items = try MCPSelection.servers(
            environment: cliEnvironment(), host: host, match: match)
        try output.render(MCPSelection.rows(items), lines: MCPSelection.lines(items))
    }
}

struct MCPMutationCommand {
    var action: ExtensionAction
    var name: String?
    var host: String?
    var match: String?
    var output: OutputOptions
    var mutation: MutationOptions

    func run() throws {
        guard name != nil || match != nil else {
            throw CLIUsageError("supply a server <name> or --match <text>")
        }
        let environment = try cliEnvironment()
        let inventory = AgentExtensionReader(environment: environment).read()
        let matched = try MCPSelection.servers(
            environment: environment, host: host, match: match, name: name)
        guard !matched.isEmpty else { throw CLIError("No MCP servers matched") }
        let actionable = matched.filter { item in
            switch action {
            case .disable: item.enabled != false
            case .enable: item.enabled != true
            case .remove: true
            }
        }
        guard !actionable.isEmpty else {
            print("Every matched server is already in the target state.")
            return
        }
        let (plan, lines) = try self.plan(
            actionable, inventory: inventory, environment: environment)
        guard !plan.batch.commands.isEmpty, mutation.yes else {
            return try preview(plan, lines: lines)
        }
        if !output.json, !lines.isEmpty { print(lines.joined(separator: "\n")) }
        let report = try ScanEngine(environment: environment)
            .scan(ScanRequest(explicitRoots: [], scope: .all))
        try mutation.apply(
            plan.batch, report: report, environment: environment, output: output,
            deletionOnlyDanger: true)
    }

    private func plan(
        _ items: [AgentExtension], inventory: ExtensionInventory, environment: SukiruEnvironment
    ) throws -> (HookCleanupPlan, [String]) {
        let requests = items.map {
            HookCleanupRequest(action: action.rawValue + "-extension", extensionID: $0.id)
        }
        let request = ScanRequest(explicitRoots: [], scope: .all)
        let plugins = PluginInventoryReader(environment: environment).read(request)
        let hooks = HookInventoryReader(environment: environment).read(request, plugins: plugins)
        let plan = try HookCleanupPlanner(environment: environment).plan(
            requests: requests, inventory: hooks,
            extensions: ExtensionInventory(extensions: inventory.extensions))
        var lines = plan.instructions
        if action == .disable, !plan.instructions.isEmpty {
            lines.append(
                "Hint: hosts without a switch cannot be disabled in place; "
                    + "use `sukiru mcp remove` to remove the server instead.")
        }
        return (plan, lines)
    }

    /// The no-change rendering: the instructions and the batch, changing nothing.
    private func preview(_ plan: HookCleanupPlan, lines: [String]) throws {
        if output.json {
            try output.render(plan, lines: lines)
        } else if plan.batch.commands.isEmpty {
            print((lines + ["No applicable changes."]).joined(separator: "\n"))
        } else {
            print((lines + plan.batch.reviewLines).joined(separator: "\n"))
            print("Review the plan, then re-run with --yes to execute.")
        }
    }
}

extension CLI {
    static let mcpSelectionOptions: [CLIOption] = [
        CLIOption("host", takesValue: true, help: "Agent Host identifier."),
        CLIOption(
            "match", takesValue: true,
            help: "Case-insensitive substring of the server name or endpoint.")
    ]

    static let mcpCommands: [CLICommand] =
        [
            CLICommand(
                path: "mcp",
                abstract: "List and switch MCP servers across every agent.",
                options: []),
            CLICommand(
                path: "mcp list",
                abstract: "Every user-scope MCP server across all hosts.",
                options: mcpSelectionOptions + outputOptions
            ) { arguments in
                try MCPListCommand(
                    host: arguments.string("host"), match: arguments.string("match"),
                    output: OutputOptions(arguments)
                ).run()
            }
        ]
        + ExtensionAction.allCases.map { action in
            CLICommand(
                path: "mcp \(action.rawValue)",
                abstract:
                    "\(action.rawValue.capitalized) servers by exact name and/or --match, across all hosts.",
                options: mcpSelectionOptions + outputOptions + [
                    CLIOption(
                        "yes", takesValue: false, help: "Execute without the review-only stop."),
                    CLIOption(
                        "confirm-dangerous", takesValue: false,
                        help: "Separately acknowledge host-command deletion and rollback limits."),
                    CLIOption(
                        "command-timeout", takesValue: true,
                        help: "Per-command timeout in positive seconds.")
                ],
                argument: CLIPositional(
                    name: "name", required: false, help: "Exact server name.")
            ) { arguments in
                try MCPMutationCommand(
                    action: action, name: arguments.positional, host: arguments.string("host"),
                    match: arguments.string("match"), output: OutputOptions(arguments),
                    mutation: try MutationOptions(arguments)
                ).run()
            }
        }
}
