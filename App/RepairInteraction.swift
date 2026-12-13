import SukiruCore

enum RepairInteraction: Equatable {
    case none
    case deciding(AppState.RepairDraft)
    case arbitrating(AppState.RepairDraft)
    case adopting(AppState.RepairDraft, repo: String, path: String)

    var draft: AppState.RepairDraft? {
        switch self {
        case .deciding(let draft), .arbitrating(let draft), .adopting(let draft, _, _): draft
        case .none: nil
        }
    }
}

extension AppState {
    var repairDraft: RepairDraft? { repairInteraction.draft }

    var showingArbitrationSheet: Bool {
        get {
            if case .arbitrating = repairInteraction { return true }
            return false
        }
        set {
            guard !newValue, case .arbitrating(let draft) = repairInteraction else { return }
            repairInteraction = .deciding(draft)
        }
    }

    var showingAdoptSheet: Bool {
        get {
            if case .adopting = repairInteraction { return true }
            return false
        }
        set {
            guard !newValue, case .adopting(let draft, _, _) = repairInteraction
            else { return }
            repairInteraction = .deciding(draft)
        }
    }

    var adoptRepo: String {
        get {
            guard case .adopting(_, let repo, _) = repairInteraction else { return "" }
            return repo
        }
        set {
            guard case .adopting(let draft, _, let path) = repairInteraction else { return }
            repairInteraction = .adopting(draft, repo: newValue, path: path)
        }
    }

    var adoptPath: String {
        get {
            guard case .adopting(_, _, let path) = repairInteraction else { return "" }
            return path
        }
        set {
            guard case .adopting(let draft, let repo, _) = repairInteraction else { return }
            repairInteraction = .adopting(draft, repo: repo, path: newValue)
        }
    }
}
