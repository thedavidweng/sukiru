import Foundation
import SukiruCore

/// The `--json` result of a mutation that has nothing to change.
struct MCPNoOpResult: Encodable {
    let action: String
    let changed: Bool
    let message: String
    let skipped: [String]
}

/// One row of `sukiru mcp list`.
struct MCPServerRow: Encodable {
    let host: String
    let name: String
    let enabled: Bool?
    let installed: Bool
    let endpoint: String?
    let producer: String
    let file: String
}

enum MCPSelection {
    static func host(_ id: String) throws -> ExtensionHost {
        // `antigravity-cli` names the same Antigravity host elsewhere in the CLI.
        let id = id == "antigravity-cli" ? "antigravity" : id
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

    static func detector(environment: SukiruEnvironment) -> HostDetector {
        HostDetector(environment: environment, fileSystem: DefaultFileSystemProbe())
    }

    static func isInstalled(_ item: AgentExtension, detector: HostDetector) -> Bool {
        detector.installed(item.host) != false
    }

    static func rows(_ items: [AgentExtension], detector: HostDetector) -> [MCPServerRow] {
        items.map {
            MCPServerRow(
                host: $0.host.agentID, name: $0.name, enabled: $0.enabled,
                installed: isInstalled($0, detector: detector), endpoint: $0.detail,
                producer: $0.producer, file: $0.path)
        }
    }

    static func lines(_ items: [AgentExtension], detector: HostDetector) -> [String] {
        let rows = items.map { item in
            let state =
                isInstalled(item, detector: detector)
                ? item.enabled.map { $0 ? "on" : "off" } ?? "unknown" : "not installed"
            return (
                item.host.agentID, item.name, state,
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
        let environment = try cliEnvironment()
        let items = try MCPSelection.servers(
            environment: environment, host: host, match: match)
        let detector = MCPSelection.detector(environment: environment)
        try output.render(
            MCPSelection.rows(items, detector: detector),
            lines: MCPSelection.lines(items, detector: detector))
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
        // An empty selector would otherwise match every server on every host.
        if name?.trimmingCharacters(in: .whitespaces).isEmpty == true {
            throw CLIUsageError("the server <name> must not be empty")
        }
        if match?.trimmingCharacters(in: .whitespaces).isEmpty == true {
            throw CLIUsageError("--match <text> must not be empty")
        }
        let environment = try cliEnvironment()
        let inventory = AgentExtensionReader(environment: environment).read()
        let matched = try MCPSelection.servers(
            environment: environment, host: host, match: match, name: name)
        guard !matched.isEmpty else { throw CLIError("No MCP servers matched") }
        let detector = MCPSelection.detector(environment: environment)
        let skipped = reportSkipped(matched, detector: detector)
        let actionable = actionable(matched.filter { !skipped.contains($0) })
        guard !actionable.isEmpty else {
            let message =
                skipped.isEmpty
                ? "Every matched server is already in the target state."
                : "No matched server can be changed; skipped entries belong to agents that are not installed."
            if output.json {
                try output.render(
                    MCPNoOpResult(
                        action: action.rawValue, changed: false, message: message,
                        skipped: skipped.map { "\($0.host.agentID)/\($0.name)" }),
                    lines: [message])
            } else if skipped.isEmpty {
                print(message)
            }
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

    private func reportSkipped(
        _ matched: [AgentExtension], detector: HostDetector
    ) -> [AgentExtension] {
        guard action != .remove else { return [] }
        let skipped = matched.filter { !MCPSelection.isInstalled($0, detector: detector) }
        for item in skipped {
            let line =
                "\(item.host.agentID)/\(item.name): \(item.host.displayName) is not installed. "
                + "Run sukiru doctor --mcp --fix to clean up leftovers."
            if output.json {
                emitError(line)
            } else {
                print(line)
            }
        }
        return skipped
    }

    private func actionable(_ items: [AgentExtension]) -> [AgentExtension] {
        items.filter { item in
            switch action {
            case .disable: item.enabled != false
            case .enable: item.enabled != true
            case .remove: true
            }
        }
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
