import Foundation

/// Whether the magpie library owns an MCP server. This probe runs only while
/// planning an MCP change, never during scans: `magpie library sync` rewrites
/// managed servers into every agent, so a per-agent switch is undone unless
/// the library itself turns the server off. Sukiru never runs magpie mutations.
struct MagpieLibraryProbe: Sendable {
    static let appPath = "/Applications/magpie.app/Contents/MacOS/magpie"
    let environment: SukiruEnvironment

    /// True when `magpie library mcp show <name>` exits 0. Any failure to find
    /// or run magpie means no warning, never an error.
    func owns(_ name: String) -> Bool {
        guard let executable = resolve() else { return false }
        var variables = ProcessInfo.processInfo.environment
        variables["HOME"] = environment.home
        let invocation = SubprocessInvocation(
            argv: [executable, "library", "mcp", "show", name],
            executablePath: executable, environment: variables,
            workingDirectory: nil, stdoutPath: "/dev/null", stderrPath: "/dev/null")
        return (try? Subprocess.run(invocation, timeout: 10))?.termination == .exited(0)
    }

    /// `magpie library sync` rewrites the servers it owns, so a per-agent change reverts.
    static func warning(for name: String) -> String {
        "\(name) comes from the magpie library. To turn it off for every agent, "
            + "run `magpie library mcp off \(name)`."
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
