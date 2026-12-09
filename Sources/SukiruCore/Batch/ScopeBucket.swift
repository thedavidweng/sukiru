import Foundation

/// Ownership-bucket parsing shared by planners, snapshots, and execution.
enum ScopeBucket {
    /// The bucket (`user` / `project:<root>`) a raw or already-normalized
    /// workspace id belongs to; host and legacy suffixes fold into their scope.
    static func id(forWorkspaceID workspaceID: String) -> String {
        if workspaceID == "user" || workspaceID.hasPrefix("host:") {
            return "user"
        }
        guard let root = projectRoot(in: workspaceID) else {
            return workspaceID
        }
        return "project:" + root
    }

    static func id(for workspace: Workspace) -> String {
        guard workspace.kind == .project else {
            return "user"
        }
        return id(forWorkspaceID: workspace.id)
    }

    /// The project root of a raw workspace id or bucket id, stripping any
    /// host/legacy suffix after `#`.
    static func projectRoot(in id: String) -> String? {
        guard id.hasPrefix("project:") else {
            return nil
        }
        let rest = id.dropFirst("project:".count)
        let end = rest.firstIndex(of: "#") ?? rest.endIndex
        return String(rest[..<end])
    }
}
