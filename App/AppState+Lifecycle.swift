import Foundation
import SukiruCore
import SwiftUI

extension LifecycleAction {
    var title: LocalizedStringResource {
        switch self {
        case .update: "Update"
        case .uninstall: "Uninstall"
        case .pin: "Pin"
        case .unpin: "Unpin"
        case .restore: "Restore Files"
        case .migrate: "Move to the Other Installer"
        }
    }
}

extension LifecycleRequest {
    /// The queued-change label in Pending Changes; a pin names its ref and a
    /// migration names the ledger it moves to.
    var queueTitle: String {
        if action == .pin, let pinRef {
            return String(localized: "Pin to \(pinRef)")
        }
        if action == .migrate {
            return skill.ownership == .vercel
                ? String(localized: "Move to gh skill") : String(localized: "Move to npx skills")
        }
        return String(localized: action.title)
    }
}

extension Skill {
    /// The Library's move action, named for the ledger it moves to.
    var migrationTitle: LocalizedStringKey {
        ownership == .vercel ? "Move to gh skill" : "Move to npx skills"
    }

    /// What the move does, as the button's help.
    var migrationHelp: LocalizedStringKey {
        ownership == .vercel
            ? "Reinstall this skill under gh skill (adds to Pending Changes)"
            : "Reinstall this skill under npx skills (adds to Pending Changes)"
    }
}

/// Library updates and uninstalls of ledger-owned skills. They queue beside
/// Health repairs and check out in the same batch, so the same single
/// confirmation, snapshot, and rollback cover them.
@MainActor
extension AppState {

    func hasQueuedLibraryChange(for skill: Skill) -> Bool {
        queuedLifecycle(for: skill) != nil
            || orphanFinding(for: skill).flatMap(cartItem(for:)) != nil
    }

    /// Group actions are available only when every selected skill supports them.
    func canQueueLifecycle(_ action: LifecycleAction, for skills: [Skill]) -> Bool {
        !skills.isEmpty
            && skills.allSatisfy {
                !hasQueuedLibraryChange(for: $0) && lifecycleBlocker(action, for: $0) == nil
            }
    }

    func queueLifecycle(_ action: LifecycleAction, for skills: [Skill]) {
        for skill in skills { queueLifecycle(action, for: skill) }
    }

    /// Group migration leaves one ledger, so every selected skill must share it.
    func sharedLedgerOwnership(of skills: [Skill]) -> Ownership? {
        guard let ownership = skills.first?.ownership,
            ownership == .vercel || ownership == .github,
            skills.allSatisfy({ $0.ownership == ownership })
        else { return nil }
        return ownership
    }

    func removeQueuedLibraryChanges(for skills: [Skill]) {
        for skill in skills {
            if let request = queuedLifecycle(for: skill) {
                removeFromCart(request)
            }
            if let item = orphanFinding(for: skill).flatMap(cartItem(for:)) {
                removeFromCart(item)
            }
        }
    }

    func canUninstall(_ skills: [Skill]) -> Bool {
        !skills.isEmpty
            && skills.allSatisfy {
                !hasQueuedLibraryChange(for: $0)
                    && (orphanFinding(for: $0) != nil
                        || lifecycleBlocker(.uninstall, for: $0) == nil)
            }
    }

    func queueUninstall(for skills: [Skill]) {
        for skill in skills {
            if orphanFinding(for: skill) != nil {
                deleteOrphan(skill)
            } else {
                queueLifecycle(.uninstall, for: skill)
            }
        }
    }

    func lifecycleBlocker(_ action: LifecycleAction, for skill: Skill) -> LifecycleBlocker? {
        CommandBatchBuilder.lifecycleBlocker(
            skill: skill, action: action, capabilities: capabilities, report: report)
    }

    /// Pin (or Unpin, once pinned) is a gh write, so it is offered only
    /// when nothing would withhold it and no change is already queued.
    func offersPinChange(for skill: Skill) -> Bool {
        guard skill.ownership == .github, let github = skill.provenance.github else {
            return false
        }
        return queuedLifecycle(for: skill) == nil
            && lifecycleBlocker(github.pinned ? .unpin : .pin, for: skill) == nil
    }

    func offersRestore(for skill: Skill) -> Bool {
        skill.ownership == .github && lifecycleBlocker(.restore, for: skill) == nil
    }

    /// Moving a skill to the other installer's ledger follows its ownership:
    /// one ledger owns it today, the other ledger receives it, and nothing
    /// may already be queued for it.
    func offersMigration(for skill: Skill) -> Bool {
        guard skill.ownership == .vercel || skill.ownership == .github else { return false }
        return queuedLifecycle(for: skill) == nil
            && lifecycleBlocker(.migrate, for: skill) == nil
    }

    func queuedLifecycle(for skill: Skill) -> LifecycleRequest? {
        let id = Self.skillID(skill)
        return lifecycleQueue.first { Self.skillID($0.skill) == id }
    }

    /// Queues an update, uninstall, pin, unpin, or restore, replacing any
    /// earlier one for the skill. A pin without a valid ref is refused.
    func queueLifecycle(_ action: LifecycleAction, for skill: Skill, pinRef: String? = nil) {
        guard lifecycleBlocker(action, for: skill) == nil else { return }
        if action == .pin {
            guard let pinRef, LifecycleRequest.isValidPinRef(pinRef) else { return }
        }
        let id = Self.skillID(skill)
        lifecycleQueue.removeAll { Self.skillID($0.skill) == id }
        lifecycleQueue.append(LifecycleRequest(skill: skill, action: action, pinRef: pinRef))
    }

    /// The skills in the Library's selected scope, before any filter: a
    /// filter only narrows the view, so updates still cover the whole scope.
    var skillsInLibraryScope: [Skill] {
        report?.skills.filter(isInLibraryScope) ?? []
    }

    func isInLibraryScope(_ skill: Skill) -> Bool {
        switch libraryScope {
        case .all: true
        case .user: skill.scope == .user
        case .project(let root): skill.scope == .project && projectRoot(of: skill) == root
        case .agent(let agent): agentIndex.readers[Self.skillID(skill)]?.contains(agent.id) == true
        }
    }

    func removeFromCart(_ request: LifecycleRequest) {
        lifecycleQueue.removeAll { $0 == request }
    }

    /// The skills Update All would queue: updatable and not yet queued.
    func updatableSkills(_ skills: [Skill]) -> [Skill] {
        skills.filter {
            lifecycleBlocker(.update, for: $0) == nil && queuedLifecycle(for: $0) == nil
        }
    }

    /// Update All: queues every updatable skill and checks out the whole
    /// cart, like Fix All. Installer-owned skills that cannot be updated
    /// here (a missing CLI, a cross-ledger write) are listed as not included.
    func updateAll(_ skills: [Skill]) {
        for skill in updatableSkills(skills) {
            queueLifecycle(.update, for: skill)
        }
        let withheld = withheldUpdates(skills)
        checkout()
        fixSkipped += withheld
    }

    /// Why each installer-owned skill among `skills` cannot be updated here.
    func withheldUpdates(_ skills: [Skill]) -> [String] {
        skills.compactMap { skill in
            guard skill.ownership == .vercel || skill.ownership == .github,
                let blocker = lifecycleBlocker(.update, for: skill)
            else { return nil }
            return blocker.refusal(.update, skill: skill)
        }
    }

    /// Drops the Library changes a succeeded batch carried, host removals
    /// included; failed ones stay queued for another try.
    func dequeueLifecycle(completedBy batch: CommandBatch, status: BatchStatus?) {
        guard status == .succeeded else { return }
        let done = Set(batch.findingRefs.map(\.findingID))
        lifecycleQueue.removeAll { done.contains($0.id) }
        hostRemovalQueue.removeAll { done.contains($0.id) }
    }
}
