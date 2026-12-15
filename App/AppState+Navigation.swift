extension AppState {
    /// Sidebar surfaces. Settings lives in the standard macOS Settings scene.
    enum Surface: String, CaseIterable, Identifiable, Hashable {
        case library
        /// One host's plugins (`pluginHost`); each host's plugin system is its own.
        case plugins
        case hooks
        /// One host's auto-loaded extension files (`hookState.extensionHost`).
        case extensions
        /// Every MCP server across all hosts, grouped by server name.
        case mcpServers
        case health
        case pending
        case snapshots
        case search

        var id: String { rawValue }
    }

    enum LibraryScope: Hashable {
        case all
        case user
        case project(String)
        /// The user skills one agent reads.
        case agent(SidebarAgent)
    }

    var isProjectScopeSelected: Bool {
        if case .project = libraryScope { return true }
        return false
    }
}
