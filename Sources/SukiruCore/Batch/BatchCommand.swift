import Foundation

/// One command in a batch.
public struct BatchCommand: Codable, Equatable, Sendable {
    /// The complete argument vector, nothing elided.
    public let argv: [String]
    /// Human-readable rendering of the same invocation.
    public let displayString: String
    public let owningCLI: OwningCLI
    /// Non-empty rationale referencing the finding the command addresses.
    public let intent: String
    public let dangerFlags: [DangerFlag]
    /// Danger prose, present whenever `dangerFlags` is non-empty.
    public let warning: String?
    /// Cross-ledger skills endangered by a name-based removal, when
    /// detectable from the scan.
    public let atRiskSkills: [AtRiskSkill]
    /// Consequence text for destructive-by-design commands:
    /// the English rendering of `consequenceKind`.
    public let consequence: String?
    /// The structured consequence, for presentation layers that localize.
    public let consequenceKind: CommandConsequence?
    /// The working directory the command must run in: the project root for
    /// project-scope `npx` commands (the CLI resolves `-p` literally from
    /// cwd — research/cli-surface-npx.md); nil elsewhere.
    public let workingDirectory: String?
    /// Verified file-backed mutation bounds of an official host operation.
    public let captureRoots: [String]?
    public let hookPreconditions: [HookFilePrecondition]?

    public init(
        argv: [String],
        displayString: String,
        owningCLI: OwningCLI,
        intent: String,
        dangerFlags: [DangerFlag],
        warning: String?,
        atRiskSkills: [AtRiskSkill] = [],
        consequence: CommandConsequence? = nil,
        workingDirectory: String? = nil,
        captureRoots: [String]? = nil,
        hookPreconditions: [HookFilePrecondition]? = nil
    ) {
        self.argv = argv
        self.displayString = displayString
        self.owningCLI = owningCLI
        self.intent = intent
        self.dangerFlags = dangerFlags
        self.warning = warning
        self.atRiskSkills = atRiskSkills
        self.consequence = consequence?.text
        self.consequenceKind = consequence
        self.workingDirectory = workingDirectory
        self.captureRoots = captureRoots
        self.hookPreconditions = hookPreconditions
    }

    /// A copy with extra warning prose appended, everything else identical.
    func addingWarning(_ text: String) -> BatchCommand {
        BatchCommand(
            argv: argv, displayString: displayString, owningCLI: owningCLI, intent: intent,
            dangerFlags: dangerFlags,
            warning: [warning, text].compactMap { $0 }.joined(separator: " "),
            atRiskSkills: atRiskSkills, consequence: consequenceKind,
            workingDirectory: workingDirectory, captureRoots: captureRoots,
            hookPreconditions: hookPreconditions)
    }

    /// The direct file operation this command performs, if it is one.
    public var fileOperation: FileOperation? {
        FileOperation(argv: argv)
    }

    /// Shell-style rendering of an argv: arguments containing anything
    /// outside a conservative safe set are single-quoted.
    public static func display(for argv: [String]) -> String {
        argv.map(shellQuoted).joined(separator: " ")
    }

    private static func shellQuoted(_ argument: String) -> String {
        let safe = !argument.isEmpty && argument.allSatisfy(isSafeCharacter)
        if safe {
            return argument
        }
        return "'" + argument.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private static func isSafeCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || "_./:=@+-".contains(character)
    }
}

/// A batch's reference to the finding that motivated a decision:
/// the finding ID plus the wire fields it round-trips to.
public struct FindingRef: Codable, Equatable, Sendable {
    public let findingID: String
    public let ruleID: String
    public let skillName: String?
    public let workspaceID: String

    public init(findingID: String, ruleID: String, skillName: String?, workspaceID: String) {
        self.findingID = findingID
        self.ruleID = ruleID
        self.skillName = skillName
        self.workspaceID = workspaceID
    }
}

/// The user decision record that produced part of a batch.
public struct BatchDecision: Codable, Equatable, Sendable {
    public let findingID: String
    public let action: DecisionAction
    public let choice: DecisionChoice?

    public init(findingID: String, action: DecisionAction, choice: DecisionChoice?) {
        self.findingID = findingID
        self.action = action
        self.choice = choice
    }
}
