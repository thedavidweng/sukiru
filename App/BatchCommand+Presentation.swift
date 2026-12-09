import Foundation
import SukiruCore

/// Localized review copy for batch commands. Core keeps English prose for
/// batch files and the CLI; the app renders the same facts from the
/// command's structure (argv, danger flags, consequence kind) instead.
extension BatchCommand {
    /// The danger and consequence notes the user reviews before running.
    var reviewNotes: [String] {
        var notes: [String] = []
        if let warning = localizedWarning ?? warning {
            notes.append(warning)
        }
        if let consequence = consequenceKind.map(\.localizedText) ?? consequence {
            notes.append(consequence)
        }
        return notes
    }

    private var localizedWarning: String? {
        if owningCLI == .orca {
            return String(
                localized: "hook.warning.orcaDisable"
            )
        }
        if owningCLI == .vercel, dangerFlags.contains(.dangerousDeletion), argv.count > 3 {
            let name = argv[3]
            return atRiskSkills.isEmpty
                ? String(localized: "command.warning.removeByName \(name)")
                : String(localized: "command.warning.removeByNameAtRisk \(name)")
        }
        switch fileOperation {
        case .deleteDirectory:
            return dangerFlags.contains(.ownerlessCleanup)
                ? String(localized: "command.warning.deleteOwnerless")
                : String(localized: "command.warning.deleteGitHubSkill")
        case .deleteLink:
            return String(localized: "command.warning.deleteLink")
        case .relink:
            return dangerFlags.contains(.discardsLocalChanges)
                ? String(localized: "command.warning.relinkDiverged")
                : String(localized: "command.warning.relink")
        case .link:
            return String(localized: "command.warning.link")
        case .materialize:
            return String(localized: "command.warning.materialize")
        case .removeLeftoverSkillsDir:
            return String(localized: "command.warning.removeLeftover")
        case .movePlugin:
            return String(
                localized:
                    "plugin.disableLocal.warning"
            )
        case .replaceHookSource(let path, _, _):
            guard HookCleanupPlanner.changesDefinitions(displayString: displayString) else {
                return String(localized: "hook.warning.remove")
            }
            return path.hasSuffix("/hooks.json")
                ? String(localized: "hook.warning.editCodex")
                : String(localized: "hook.warning.edit")
        case .deleteHookHelper(let path, _):
            return String(localized: "Deletes only the unreferenced producer helper: \(path)")
        case .deleteAgentExtension(let path, _):
            return String(localized: "Deletes only this extension: \(path)")
        case .removeHermesPlugin(let path, _, let name):
            return String(localized: "Removes only \(name) from plugins.enabled in \(path)")
        case .editAgentConfig(let path, _, _):
            return String(localized: "Changes only the documented entry in \(path)")
        case .moveAgentExtension(let path, _, let destination):
            return String(localized: "Moves only \(path) to \(destination)")
        case .replaceConfigSource:
            return String(localized: "plugin.codexEnablement.warning")
        case nil:
            return nil
        }
    }

    /// The at-risk skills as a locale-formatted list ("a (GitHub) and b
    /// (Ownerless)").
    var atRiskList: String {
        atRiskSkills.map { skill in
            let owner = Ownership(rawValue: skill.ownership).map { String(localized: $0.title) }
            return owner.map { String(localized: "\(skill.skill) (\($0))") } ?? skill.skill
        }
        .formatted(.list(type: .and))
    }
}

extension FileOperation {
    /// A plain-language line for the operation; CLI commands show their
    /// exact command line instead.
    var localizedSummary: String {
        switch self {
        case .deleteDirectory(let path):
            return String(localized: "Delete the folder \(Self.display(path))")
        case .deleteLink(let path):
            return String(localized: "Delete the link \(Self.display(path))")
        case .relink(let path, let target), .link(let path, let target):
            return String(
                localized: "Link \(Self.display(path)) to \(Self.display(target))",
                comment: "Direct file operation: the first path becomes a link to the second.")
        case .materialize(let path):
            return String(localized: "Replace the link \(Self.display(path)) with a copy")
        case .removeLeftoverSkillsDir(let path):
            return String(localized: "Remove the leftover folder \(Self.display(path))")
        case .movePlugin(let path, let destination):
            return String(
                localized:
                    "Move \(Self.display(path)) to \(Self.display(destination)) to disable loading")
        case .replaceHookSource(let path, _, _):
            return String(localized: "Remove selected hooks from \(Self.display(path))")
        case .deleteHookHelper(let path, _):
            return String(localized: "Delete unreferenced hook helper \(Self.display(path))")
        case .deleteAgentExtension(let path, _):
            return String(localized: "Delete the extension \(Self.display(path))")
        case .removeHermesPlugin(let path, _, let name):
            return String(localized: "Remove \(name) from plugins.enabled in \(Self.display(path))")
        case .editAgentConfig(let path, _, _):
            return String(localized: "Edit one documented entry in \(Self.display(path))")
        case .moveAgentExtension(let path, _, let destination):
            return String(localized: "Move \(Self.display(path)) to \(Self.display(destination))")
        case .replaceConfigSource(let path, _, _, let pluginID, let enabled):
            let key = "[plugins.\"\(pluginID)\"] enabled = \(enabled)"
            return String(
                localized: "Set \(key) in \(Self.display(path))",
                comment:
                    "Direct edit of one documented Codex config key; the key is not translated.")
        }
    }

    /// Hook additions and edits share removal's verb; the core display string tells them apart.
    static func localizedSummary(argv: [String], displayString: String) -> String? {
        guard let operation = FileOperation(argv: argv) else { return nil }
        let changesHooks = HookCleanupPlanner.changesDefinitions(displayString: displayString)
        if case .replaceHookSource(let path, _, _) = operation, changesHooks {
            return String(localized: "Change hooks in \(display(path))")
        }
        return operation.localizedSummary
    }

    private static func display(_ path: String) -> String {
        (path as NSString).abbreviatingWithTildeInPath
    }
}

extension CommandConsequence {
    var localizedText: String {
        switch self {
        case .resetsToUpstream:
            return String(localized: "consequence.resetsToUpstream")
        case .resetsToUpstreamErasingGitHubProvenance:
            return String(localized: "consequence.resetsToUpstreamErasingGitHubProvenance")
        case .resetsToGitHubRef:
            return String(localized: "consequence.resetsToGitHubRef")
        case .mergeOverwritesCollidingFiles:
            return String(localized: "consequence.mergeOverwritesCollidingFiles")
        case .recordsInVercelGlobalLock:
            return String(localized: "consequence.recordsInVercelGlobalLock")
        case .pinsGitHubSkill(let ref):
            return String(localized: "consequence.pinsGitHubSkill \(ref)")
        case .unpinsAndUpdates:
            return String(localized: "consequence.unpinsAndUpdates")
        case .replacesCopiesWithSharedLinks:
            return String(localized: "consequence.replacesCopiesWithSharedLinks")
        case .removesOnlyStaleLockEntry(let skill):
            return String(localized: "consequence.removesOnlyStaleLockEntry \(skill)")
        case .restoresSharedCopy(let paths):
            return String(localized: "consequence.restoresSharedCopy \(Self.list(paths))")
        case .removesLockedSkill(let skill, let paths):
            return String(localized: "consequence.removesLockedSkill \(skill) \(Self.list(paths))")
        case .migratesToGitHub:
            return String(localized: "consequence.migratesToGitHub")
        case .entersVercelLedger:
            return String(localized: "consequence.entersVercelLedger")
        case .writesGitHubProvenance(let agent, let pinRef):
            if let pinRef, !pinRef.isEmpty {
                return String(
                    localized: "consequence.writesGitHubProvenancePinned \(agent) \(pinRef)")
            }
            return String(localized: "consequence.writesGitHubProvenance \(agent)")
        }
    }

    private static func list(_ paths: [String]) -> String {
        paths.map { ($0 as NSString).abbreviatingWithTildeInPath }.formatted(.list(type: .and))
    }
}

/// Plain-language lines describing what a batch changes, counted by kind.
struct BatchSummary {
    private enum Kind: CaseIterable {
        case deleteLink, relink, relinkDiverged, link, materialize, deleteDirectory
        case removeLeftover, disablePlugin, hostPlugin, remove, install, reinstall, pin, unpin,
            update, hookCleanup, hookChange, addOnChange

        init(_ command: BatchCommand) {
            if HookCleanupPlanner.changesDefinitions(displayString: command.displayString) {
                self = .hookChange
            } else if let operation = command.fileOperation {
                self = Self.fileOperation(
                    operation,
                    discardsLocalChanges: command.dangerFlags.contains(
                        .discardsLocalChanges))
            } else {
                self = Self.cliCommand(command)
            }
        }

        private static func fileOperation(
            _ operation: FileOperation, discardsLocalChanges: Bool
        ) -> Kind {
            switch operation {
            case .deleteLink: .deleteLink
            case .relink: discardsLocalChanges ? .relinkDiverged : .relink
            case .link: .link
            case .materialize: .materialize
            case .deleteDirectory: .deleteDirectory
            case .removeLeftoverSkillsDir: .removeLeftover
            case .movePlugin: .disablePlugin
            case .replaceConfigSource: .hostPlugin
            case .replaceHookSource, .deleteHookHelper: .hookCleanup
            case .deleteAgentExtension, .removeHermesPlugin, .editAgentConfig, .moveAgentExtension:
                .addOnChange
            }
        }

        private static func cliCommand(_ command: BatchCommand) -> Kind {
            if command.owningCLI == .orca { return .hookCleanup }
            if [
                .claude, .codex, .opencode, .cursor, .antigravity, .pi, .hermes, .dsh, .droid,
                .openclaude, .devin, .grok, .gemini
            ].contains(command.owningCLI) {
                return .hostPlugin
            }
            switch command.consequenceKind {
            case .pinsGitHubSkill: return .pin
            case .unpinsAndUpdates: return .unpin
            default: break
            }
            switch (command.argv.first, command.argv.dropFirst(2).first) {
            case ("npx", "remove"): return .remove
            // A forced gh install re-anchors a skill already on disk
            // (Restore Files, adoption, keep-GitHub arbitration).
            case ("gh", "install") where command.argv.contains("--force"): return .reinstall
            case ("npx", "add"), ("gh", "install"): return .install
            default: return .update
            }
        }

        /// One update or unpin command can name several skills.
        var countsNames: Bool { self == .update || self == .unpin }

        func line(_ count: Int) -> String {
            hookLine(count) ?? fileOperationLine(count) ?? cliCommandLine(count)
        }

        private func hookLine(_ count: Int) -> String? {
            switch self {
            case .hookCleanup: String(localized: "Clean up \(count) hook sources or helpers")
            case .hookChange: String(localized: "summary.hookChange \(count)")
            case .addOnChange: String(localized: "summary.addOnChange \(count)")
            default: nil
            }
        }

        private func fileOperationLine(_ count: Int) -> String? {
            switch self {
            case .deleteLink: String(localized: "summary.deleteLink \(count)")
            case .relink: String(localized: "summary.relink \(count)")
            case .relinkDiverged: String(localized: "summary.relinkDiverged \(count)")
            case .link: String(localized: "summary.link \(count)")
            case .materialize: String(localized: "summary.materialize \(count)")
            case .deleteDirectory: String(localized: "summary.deleteDirectory \(count)")
            case .removeLeftover: String(localized: "summary.removeLeftover \(count)")
            case .disablePlugin: String(localized: "summary.disablePlugin \(count)")
            case .hostPlugin: String(localized: "summary.hostPlugin \(count)")
            default: nil
            }
        }

        private func cliCommandLine(_ count: Int) -> String {
            switch self {
            case .remove: String(localized: "summary.remove \(count)")
            case .install: String(localized: "summary.install \(count)")
            case .reinstall: String(localized: "summary.reinstall \(count)")
            case .pin: String(localized: "summary.pin \(count)")
            case .unpin: String(localized: "summary.unpin \(count)")
            default: String(localized: "summary.update \(count)")
            }
        }
    }

    let lines: [String]

    init(_ batch: CommandBatch) {
        var counts: [Kind: Int] = [:]
        var order: [Kind] = []
        for command in batch.commands {
            let kind = Kind(command)
            if counts[kind] == nil {
                order.append(kind)
            }
            let names = command.argv.dropFirst(3).prefix { !$0.hasPrefix("-") }.count
            counts[kind, default: 0] += kind.countsNames ? max(names, 1) : 1
        }
        lines = order.map { $0.line(counts[$0] ?? 0) }
    }
}
