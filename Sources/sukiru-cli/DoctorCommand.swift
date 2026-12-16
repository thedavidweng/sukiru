import SukiruCore

extension CLI {
    static let doctorCommand = CLICommand(
        path: "doctor", abstract: "Check user hooks and MCP servers without starting them.",
        options: [
            CLIOption("hooks", takesValue: false, help: "Check user hooks."),
            CLIOption("mcp", takesValue: false, help: "Check user MCP servers."),
            CLIOption(
                "fix", takesValue: false,
                help: "Remove eligible entries with missing absolute targets.")
        ] + outputOptions + mutationOptions
    ) { arguments in
        let environment = try cliEnvironment()
        let report = try ScanEngine(environment: environment).scan(ScanRequest(scope: .user))
        let hooks = report.hookInventory ?? HookInventory(hooks: [], issues: [])
        let addons = report.extensionInventory ?? ExtensionInventory(extensions: [])
        let doctor = AgentDoctor(environment: environment)
        var findings: [DoctorFinding] = []
        if arguments.flag("hooks") || !arguments.flag("mcp") {
            findings += doctor.inspect(hooks)
        }
        if arguments.flag("mcp") || !arguments.flag("hooks") {
            findings += doctor.inspect(addons)
        }
        let output = OutputOptions(arguments)
        let requests = findings.compactMap(\.repair)
        let lines = findings.map { finding in
            let action = finding.repair == nil ? "review" : "remove"
            return "[\(action)] \(finding.path) — \(finding.entry): \(finding.reason)"
        }
        guard arguments.flag("fix"), !requests.isEmpty else {
            try output.render(findings, lines: lines.isEmpty ? ["No static issues found."] : lines)
            return
        }
        let plan = try HookCleanupPlanner(environment: environment).plan(
            requests: requests, inventory: hooks, extensions: addons)
        guard plan.instructions.isEmpty else {
            throw CLIError(plan.instructions.joined(separator: "\n"))
        }
        let mutation = try MutationOptions(arguments)
        if !mutation.dryRun, !mutation.yes {
            if output.json {
                try output.render(plan, lines: lines)
            } else {
                print(
                    (lines + plan.batch.reviewLines
                        + ["Review the plan, then re-run with --yes to execute."])
                        .joined(separator: "\n"))
            }
            return
        }
        if !output.json { print(lines.joined(separator: "\n")) }
        try mutation.apply(
            plan.batch, report: report, environment: environment, output: output,
            deletionOnlyDanger: true)
    }
}
