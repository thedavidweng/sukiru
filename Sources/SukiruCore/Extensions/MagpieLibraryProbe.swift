import Foundation

/// Which agents the magpie library writes an MCP server to. This probe runs only while
/// planning an MCP change, never during scans: `magpie library sync` rewrites managed
/// servers into its target agents. Sukiru never runs magpie mutations.
struct MagpieLibraryProbe: Sendable {
    static let appPath = "/Applications/magpie.app/Contents/MacOS/magpie"
    let environment: SukiruEnvironment

    /// Server names to the magpie agents they are written to, from one read-only
    /// `magpie library` invocation. Any failure to find or run magpie means no warning.
    func libraryServers() -> [String: [String]] {
        guard let executable = resolve(), let output = libraryOutput(executable) else {
            return [:]
        }
        return Self.parse(output)
    }

    /// Parses only the `MCP servers` section. Entries marked not installed are not
    /// magpie targets; unknown agent names stay in the list because magpie expects
    /// its own names back when the target list changes.
    static func parse(_ output: String) -> [String: [String]] {
        var servers: [String: [String]] = [:]
        var inServers = false
        for rawLine in output.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(rawLine)
            if line == "MCP servers" {
                inServers = true
                continue
            }
            guard inServers else { continue }
            if !line.hasPrefix(" ") && !line.hasPrefix("\t") {
                if !line.trimmingCharacters(in: .whitespaces).isEmpty { break }
                continue
            }
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard let arrow = trimmed.range(of: "→") else { continue }
            let declaration = trimmed[..<arrow.lowerBound]
                .trimmingCharacters(in: .whitespaces)
            guard let name = declaration.split(whereSeparator: \.isWhitespace).first else {
                continue
            }
            let targets = trimmed[arrow.upperBound...].split(separator: ",").compactMap { raw in
                let agent = raw.trimmingCharacters(in: .whitespaces)
                return agent.isEmpty || agent.hasSuffix("(not installed here)") ? nil : agent
            }
            servers[String(name)] = targets
        }
        return servers
    }

    private static let hosts: [String: ExtensionHost] = [
        "agy": .antigravity,
        "amp": .amp,
        "antigravity": .antigravity,
        "claude": .claude,
        "claude-desktop": .claudeDesktop,
        "codex": .codex,
        "copilot": .copilot,
        "cursor": .cursor,
        "devin": .devin,
        "droid": .droid,
        "gemini": .gemini,
        "grok": .grok,
        "hermes": .hermes,
        "omp": .omp,
        "opencode": .opencode,
        "zed": .zed
    ]

    /// The Sukiru host a magpie agent name writes to, when Sukiru manages that host.
    static func host(for agent: String) -> ExtensionHost? {
        hosts[agent]
    }

    /// The warning fitting one planned change. Switches keep the library-wide direction:
    /// a disable can be undone by the next sync, an enable cannot, so enable gets none.
    /// A removal names the targets that would still be written, so the removed entry
    /// does not silently come back; `removedHosts` are hosts whose entries of the same
    /// server the same batch removes, and they are left out of that list.
    static func hint(
        for item: AgentExtension, action: ExtensionAction, targets: [String]?, installed: Bool?,
        removedHosts: Set<ExtensionHost> = []
    ) -> String? {
        guard item.category == .mcpServer, let targets,
            targets.contains(where: { host(for: $0) == item.host })
        else { return nil }
        if action == .remove {
            var seen: Set<String> = []
            let remaining = targets.filter { agent in
                guard host(for: agent) != item.host else { return false }
                if let other = host(for: agent), removedHosts.contains(other) { return false }
                return seen.insert(agent).inserted
            }
            return removalWarning(for: item.name, host: item.host, remaining: remaining)
        }
        guard action == .disable else { return nil }
        return installed != false ? warning(for: item.name) : nil
    }

    /// `magpie library sync` rewrites the servers it owns, so a per-agent switch reverts.
    static func warning(for name: String) -> String {
        "\(name) comes from the magpie library. To turn it off for every agent, "
            + "run `magpie library mcp off \(name)`."
    }

    /// The narrower cleanup warning for one target agent, using magpie's own target names.
    static func removalWarning(
        for name: String, host: ExtensionHost, remaining: [String]
    ) -> String {
        let agents = remaining.isEmpty ? "" : " " + remaining.joined(separator: ",")
        return "magpie writes \(name) to \(host.displayName) on every sync, so it will come back. "
            + "Run `magpie library mcp agents \(name)\(agents)` to stop that."
    }

    private func libraryOutput(_ executable: String) -> String? {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let stdout = directory.appendingPathComponent("stdout")
        let stderr = directory.appendingPathComponent("stderr")
        var variables = ProcessInfo.processInfo.environment
        variables["HOME"] = environment.home
        let invocation = SubprocessInvocation(
            argv: [executable, "library"], executablePath: executable, environment: variables,
            workingDirectory: nil, stdoutPath: stdout.path, stderrPath: stderr.path)
        guard let result = try? Subprocess.run(invocation, timeout: 10), !result.timedOut,
            result.termination == .exited(0)
        else { return nil }
        return try? String(contentsOf: stdout, encoding: .utf8)
    }

    private func resolve() -> String? {
        let onPath = (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":")
            .map { String($0) + "/magpie" }
            .first { FileManager.default.isExecutableFile(atPath: $0) }
        if let onPath { return onPath }
        // Fixture homes never read the real machine's applications.
        guard !environment.homeIsOverridden else { return nil }
        return FileManager.default.isExecutableFile(atPath: Self.appPath) ? Self.appPath : nil
    }
}
