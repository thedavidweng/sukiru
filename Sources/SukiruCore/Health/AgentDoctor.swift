import Foundation

public struct DoctorFinding: Encodable, Sendable {
    public let path: String
    public let entry: String
    public let reason: String
    public let repair: HookCleanupRequest?
}

/// Passive checks only. A failed PATH lookup is local to this process.
public struct AgentDoctor {
    let environment: SukiruEnvironment

    public init(environment: SukiruEnvironment) { self.environment = environment }

    public func inspect(_ inventory: HookInventory) -> [DoctorFinding] {
        var findings = inventory.issues.map {
            DoctorFinding(path: $0.path, entry: $0.host.rawValue, reason: $0.message, repair: nil)
        }
        for hook in inventory.hooks where hook.details["enabled"]?.boolValue != false {
            let words = hook.source.host.command(hook.details).flatMap(HookDiagnosis.words)
            let issue = words.flatMap { check($0) ?? shellReview($0) }
            guard issue != nil || hook.health.isProblem else { continue }
            let removable =
                hook.canRemove && issue?.missing == true
                && hook.attribution.producerPresent != true
            findings.append(
                DoctorFinding(
                    path: hook.source.path,
                    entry: "\(hook.event)[\(hook.groupIndex)][\(hook.handlerIndex)]",
                    reason: issue?.reason ?? hook.evidence.joined(separator: ", "),
                    repair: removable ? HookCleanupRequest(hookID: hook.id) : nil))
        }
        return findings + orphanStates()
    }

    public func inspect(_ inventory: ExtensionInventory) -> [DoctorFinding] {
        let reader = AgentExtensionReader(environment: environment)
        let detector = HostDetector(environment: environment, fileSystem: DefaultFileSystemProbe())
        var findings: [DoctorFinding] = []
        var leftovers: Set<String> = []
        for item in inventory.extensions
        where item.category == .mcpServer && detector.installed(item.host) == false {
            leftovers.insert(item.id)
            findings.append(
                DoctorFinding(
                    path: item.path, entry: item.name,
                    reason:
                        "\(item.host.displayName) is not installed; this MCP entry is a leftover",
                    repair: item.host == .zed
                        ? nil
                        : HookCleanupRequest(action: "remove-extension", extensionID: item.id)))
        }
        for source in reader.mcpSources() {
            let items = inventory.extensions.filter {
                $0.category == .mcpServer && $0.path == source.path && $0.scopeName == source.key
                    && $0.enabled != false
            }
            guard !items.isEmpty, let file = AgentExtensionReader.read(source) else { continue }
            for item in items where item.contentHash == file.hash {
                guard !leftovers.contains(item.id) else { continue }
                guard let server = file.value(at: [source.key, item.name]),
                    server["url"] == nil, server["httpUrl"] == nil,
                    let command = server["command"]
                else { continue }
                let words = command.arrayValue ?? [command] + (server["args"]?.arrayValue ?? [])
                let argv = words.prefix { $0.stringValue != nil }.compactMap(\.stringValue)
                let issue: Issue?
                if argv.count != words.count {
                    let reason =
                        check(argv)?.reason ?? "Cannot read command or arguments as strings"
                    issue = Issue(reason: reason)
                } else {
                    // A shell wrapper can hide a missing target; report it for review only.
                    issue = check(argv) ?? shellReview(argv)
                }
                guard let issue else { continue }
                findings.append(
                    DoctorFinding(
                        path: source.path, entry: item.name, reason: issue.reason,
                        repair: issue.missing
                            ? HookCleanupRequest(action: "remove-extension", extensionID: item.id)
                            : nil))
            }
        }
        return findings
    }

    private struct Issue {
        let reason: String
        var missing = false
    }

    // A shell wrapper can mask a failed lookup. Only inspect its leading literal command.
    private func shellReview(_ words: [String]) -> Issue? {
        guard words.count == 3, words[1] == "-c",
            ["sh", "bash", "zsh"].contains(URL(fileURLWithPath: words[0]).lastPathComponent),
            let name = words[2].split(whereSeparator: { $0.isWhitespace }).first,
            name.allSatisfy({ $0.isLetter || $0.isNumber || "-_./".contains($0) }),
            let issue = check([String(name)])
        else { return nil }
        return Issue(reason: "Shell command \(name): " + issue.reason)
    }

    private func check(_ words: [String]) -> Issue? {
        guard let first = words.first, !first.isEmpty else { return nil }
        let diagnosis = HookDiagnosis(environment: environment)
        if first.hasPrefix("/") {
            if let issue = target(first, executable: true) { return issue }
        } else if !first.contains("/"), diagnosis.executable(first) == nil {
            guard diagnosis.literalTargets(first) != nil else { return nil }
            return Issue(reason: "Executable not found on Sukiru's PATH")
        }
        let interpreter = URL(fileURLWithPath: first).lastPathComponent
        guard
            ["sh", "bash", "zsh", "python", "python3", "node", "ruby", "perl"].contains(
                interpreter),
            words.count > 1, words[1].hasPrefix("/")
        else { return nil }
        guard let issue = target(words[1], executable: false) else { return nil }
        // Node resolves extensions and package directories at runtime.
        if interpreter == "node" {
            return Issue(reason: "Check Node entry resolution: " + words[1])
        }
        return issue
    }

    private func target(_ path: String, executable: Bool) -> Issue? {
        guard !path.contains("/../"), !path.contains("\0"),
            !path.contains(where: { "$`*?{}[]%".contains($0) })
        else { return Issue(reason: "Path needs manual review: " + path) }
        var info = stat()
        guard stat(path, &info) == 0 else {
            if errno == ENOENT { return Issue(reason: "Missing target: " + path, missing: true) }
            return Issue(reason: "Cannot inspect target: " + path)
        }
        if info.st_mode & S_IFMT != S_IFREG { return Issue(reason: "Not a regular file: " + path) }
        if access(path, executable ? X_OK : R_OK) != 0 {
            return Issue(reason: "Insufficient permissions: " + path)
        }
        return nil
    }

    // Trust records are indexed by position. Never edit or reassign trust from an index alone.
    private func orphanStates() -> [DoctorFinding] {
        let root = environment.externalValue(for: "CODEX_HOME") ?? environment.home + "/.codex"
        let path = HostPathResolver.join(root, "config.toml")
        let source = HostPathResolver.join(root, "hooks.json")
        guard let text = try? String(contentsOfFile: path, encoding: .utf8),
            let file = HostConfigFile.json(source),
            let object = file.value.objectValue,
            let groups = (object["hooks"] ?? .object([:])).objectValue
        else { return [] }
        let lines = text.components(separatedBy: "\n")
        return CodexPluginLayout.statementStarts(lines).compactMap { index in
            // TOML allows leading whitespace before a table header.
            let line = lines[index].trimmingCharacters(in: .whitespacesAndNewlines)
            guard line.hasPrefix("["), let keys = try? PluginTOMLReader.tableKeys(line),
                keys.count == 3, keys.prefix(2) == ["hooks", "state"],
                keys[2].hasPrefix(source + ":")
            else { return nil }
            let parts = keys[2].dropFirst(source.count + 1).split(separator: ":")
            guard parts.count == 3, let group = Int(parts[1]), let handler = Int(parts[2]),
                group >= 0, handler >= 0
            else { return nil }
            let event = parts[0].replacingOccurrences(of: "_", with: "").lowercased()
            if let match = groups.first(where: { $0.key.lowercased() == event }) {
                guard let array = match.value.arrayValue else { return nil }
                if array.indices.contains(group) {
                    guard let handlers = array[group]["hooks"]?.arrayValue,
                        !handlers.indices.contains(handler)
                    else { return nil }
                }
            }
            return DoctorFinding(
                path: path, entry: keys[2], reason: "Unmatched Codex hook state", repair: nil)
        }
    }
}
