enum ScanOutcome: Equatable {
    case loaded
    case homeMissing(String)
    case failed(String)
}

enum ScanStatus: Equatable {
    case loading(lastOutcome: ScanOutcome?)
    case settled(ScanOutcome)

    var outcome: ScanOutcome? {
        switch self {
        case .loading(let outcome): outcome
        case .settled(let outcome): outcome
        }
    }

    var isRunning: Bool {
        if case .loading = self { return true }
        return false
    }
}
