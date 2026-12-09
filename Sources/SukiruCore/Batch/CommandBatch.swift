import Foundation

/// The Command Batch model.
///
/// A batch maps findings + user decisions to an ordered list of commands.
/// Ledger writes are ONLY official CLI invocations (`npx skills …`,
/// `gh skill …`); direct file operations never touch a ledger and are limited
/// to ownerless payloads, host-folder placements (dead links, link ↔ copy
/// mode), and leftover host folders, always flagged as such (ADR-0007).

/// Batch lifecycle states. Terminal states are terminal.
public enum BatchStatus: String, Codable, Equatable, Sendable, CaseIterable {
    case proposed
    case reviewed
    case executing
    case succeeded
    case failed
    case rolledBack

}

/// A refused lifecycle transition.
public enum BatchTransitionError: Error, Equatable, Sendable {
    case illegalTransition(from: BatchStatus, target: BatchStatus)

    /// Human-readable refusal naming both states.
    public var message: String {
        switch self {
        case .illegalTransition(let from, let target):
            return "illegal batch transition: '\(from.rawValue)' cannot transition to "
                + "'\(target.rawValue)'"
        }
    }
}

/// A reviewable command batch.
///
/// `snapshotID` is always present in the wire JSON — explicitly `null` until
/// execution commits the snapshot — so the type carries a
/// custom encoder instead of the synthesized omit-when-nil behavior.
public struct CommandBatch: Equatable, Sendable {
    public let id: String
    /// ISO-8601 creation timestamp.
    public let createdAt: String
    public let findingRefs: [FindingRef]
    public let decisions: [BatchDecision]
    public let commands: [BatchCommand]
    public let snapshotID: String?
    public let status: BatchStatus

    public var requiresEffectsApproval: Bool {
        commands.contains { $0.dangerFlags.contains(where: \.requiresEffectsApproval) }
    }

    public init(
        id: String,
        createdAt: String,
        findingRefs: [FindingRef],
        decisions: [BatchDecision],
        commands: [BatchCommand],
        snapshotID: String?,
        status: BatchStatus
    ) {
        self.id = id
        self.createdAt = createdAt
        self.findingRefs = findingRefs
        self.decisions = decisions
        self.commands = commands
        self.snapshotID = snapshotID
        self.status = status
    }

    /// Whether the lifecycle permits `status → target`.
    public static func allowsTransition(from status: BatchStatus, to target: BatchStatus) -> Bool {
        switch (status, target) {
        case (.proposed, .reviewed),
            (.reviewed, .executing),
            (.executing, .succeeded),
            (.executing, .failed),
            (.succeeded, .rolledBack),
            (.failed, .rolledBack):
            return true
        default:
            return false
        }
    }

    /// Returns the batch in a new status, or throws when the transition is
    /// illegal (terminal states are terminal; no rollback mid-execution).
    public func transitioned(to target: BatchStatus) throws -> CommandBatch {
        guard Self.allowsTransition(from: status, to: target) else {
            throw BatchTransitionError.illegalTransition(from: status, target: target)
        }
        return CommandBatch(
            id: id,
            createdAt: createdAt,
            findingRefs: findingRefs,
            decisions: decisions,
            commands: commands,
            snapshotID: snapshotID,
            status: target
        )
    }

    /// Deterministic JSON encoding (sorted keys) like the scan report.
    public func jsonData() throws -> Data {
        try deterministicJSONData(self)
    }
}

extension CommandBatch: Codable {
    private enum CodingKeys: String, CodingKey {
        case id
        case createdAt
        case findingRefs
        case decisions
        case commands
        case snapshotID
        case status
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decode(String.self, forKey: .id),
            createdAt: try container.decode(String.self, forKey: .createdAt),
            findingRefs: try container.decode([FindingRef].self, forKey: .findingRefs),
            decisions: try container.decode([BatchDecision].self, forKey: .decisions),
            commands: try container.decode([BatchCommand].self, forKey: .commands),
            snapshotID: try container.decodeIfPresent(String.self, forKey: .snapshotID),
            status: try container.decode(BatchStatus.self, forKey: .status)
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(findingRefs, forKey: .findingRefs)
        try container.encode(decisions, forKey: .decisions)
        try container.encode(commands, forKey: .commands)
        // Explicit null when nil, never an omitted key.
        try container.encode(snapshotID, forKey: .snapshotID)
        try container.encode(status, forKey: .status)
    }
}
