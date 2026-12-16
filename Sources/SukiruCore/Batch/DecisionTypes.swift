import Foundation

/// Repair actions in the decisions-file vocabulary.
public enum DecisionAction: String, Codable, Equatable, Sendable, CaseIterable {
    case update
    case adopt
    case cleanup
    case leave
    case arbitrate
    /// Replace host-folder copies with links into the shared skills store.
    case relink
}

/// The explicit user choice accompanying an action.
///
/// Arbitration choices encode as the strings `"keep-vercel"` / `"keep-github"`;
/// GitHub adoption carries the user-supplied source as
/// `{"repo": "owner/repo", "path": "repo-relative/skill/path"}`; Vercel
/// adoption carries `{"source": "owner/repo"}` (the skill keeps its name).
/// A name collision keeps one discovery entry as `{"keep": "/abs/path"}`.
public enum DecisionChoice: Equatable, Sendable {
    case keepVercel
    case keepGitHub
    case adoptSource(repo: String, path: String)
    case adoptVercel(source: String)
    case keepEntry(path: String)
}

extension DecisionChoice: Codable {
    private enum CodingKeys: String, CodingKey {
        case repo
        case path
        case source
        case keep
    }

    public init(from decoder: Decoder) throws {
        if let string = try? decoder.singleValueContainer().decode(String.self) {
            switch string {
            case "keep-vercel":
                self = .keepVercel
            case "keep-github":
                self = .keepGitHub
            default:
                throw DecodingError.dataCorruptedError(
                    in: try decoder.singleValueContainer(),
                    debugDescription: "unknown arbitration choice '\(string)'")
            }
            return
        }
        let object = try decoder.container(keyedBy: CodingKeys.self)
        if let source = try object.decodeIfPresent(String.self, forKey: .source) {
            self = .adoptVercel(source: source)
            return
        }
        if let path = try object.decodeIfPresent(String.self, forKey: .keep) {
            self = .keepEntry(path: path)
            return
        }
        self = .adoptSource(
            repo: try object.decode(String.self, forKey: .repo),
            path: try object.decode(String.self, forKey: .path))
    }

    public func encode(to encoder: Encoder) throws {
        switch self {
        case .keepVercel:
            var container = encoder.singleValueContainer()
            try container.encode("keep-vercel")
        case .keepGitHub:
            var container = encoder.singleValueContainer()
            try container.encode("keep-github")
        case .adoptSource(let repo, let path):
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(repo, forKey: .repo)
            try container.encode(path, forKey: .path)
        case .adoptVercel(let source):
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(source, forKey: .source)
        case .keepEntry(let path):
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(path, forKey: .keep)
        }
    }
}

/// Which official CLI a batch command belongs to.
///
/// `.file` marks the non-CLI command class: a direct file operation that
/// writes no ledger (always danger-flagged, ADR-0007).
public enum OwningCLI: String, Codable, Equatable, Sendable {
    case vercel
    case github
    case file
    case claude
    case codex
    case opencode
    case cursor
    case antigravity
    case orca
    // swiftlint:disable:next identifier_name
    case pi
    case hermes
    case dsh
    case droid
    case openclaude
    case devin
    case grok
    case gemini
    case copilot
}

/// Danger flags carried on batch commands.
public enum DangerFlag: String, Codable, Equatable, Sendable {
    /// `npx skills remove` deletes by name across ownership
    /// (collision-matrix scenario 6) — every remove carries this flag.
    case dangerousDeletion = "dangerous-deletion"
    /// The command mutates files directly instead of through an official CLI.
    case directFileOperation = "direct-file-operation"
    /// The direct file operation targets an ownerless skill's payload.
    case ownerlessCleanup = "ownerless-cleanup"
    /// The direct file operation replaces content that differs from what
    /// replaces it (a diverged host copy relinked to the shared store).
    case discardsLocalChanges = "discards-local-changes"
    /// The host may load plugin code with effects outside captured file roots.
    case pluginRuntimeEffects = "plugin-runtime-effects"
    /// The official operation changes backend state that file rollback cannot restore.
    case backendStateChange = "backend-state-change"

    public var requiresEffectsApproval: Bool {
        self == .pluginRuntimeEffects || self == .backendStateChange
    }
}

/// A skill endangered by a name-based `npx skills remove`, with the ledger
/// that owns it.
public struct AtRiskSkill: Codable, Equatable, Sendable {
    public let skill: String
    public let ownership: String

    public init(skill: String, ownership: String) {
        self.skill = skill
        self.ownership = ownership
    }
}
