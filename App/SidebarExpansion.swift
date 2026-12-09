import Foundation
import SukiruCore

/// Comma-separated scene-storage serialization for sidebar disclosure state.
enum SidebarExpansion {
    static func isExpanded(id: String, installed: Bool, storage: String) -> Bool {
        storage.split(separator: ",").contains(Substring(id)) != installed
    }

    static func storage(id: String, expanded: Bool, installed: Bool, storage: String) -> String {
        var ids = storage.split(separator: ",").map(String.init)
        ids.removeAll { $0 == id }
        if expanded != installed { ids.append(id) }
        return ids.joined(separator: ",")
    }
}
