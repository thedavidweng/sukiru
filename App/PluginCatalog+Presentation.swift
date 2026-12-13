import SukiruCore

enum PluginCatalogInstallation {
    /// `help` carries the nuance of a name-only or host-recorded match.
    case installed(help: String?)
    case configured
}

extension PluginMarketplace {
    func catalogID(_ entry: PluginCatalogEntry) -> String { id + "\n" + entry.name }

    /// A marketplace Sukiru registers, refreshes and removes. Cursor manages its
    /// account-level registrations and official catalog itself, and Codex mutates only
    /// user scope, so those get no menu.
    var allowsMarketplaceActions: Bool {
        guard host.managesMarketplaces else { return false }
        switch host {
        case .codex, .cursor: return scope == "user"
        default: return true
        }
    }
}

extension PluginCatalogEntry {
    var title: String { displayName ?? name }

    func matches(_ filter: String) -> Bool {
        filter.isEmpty
            || ([name, displayName, summary, author, homepage, repository, license]
                + ((keywords ?? []) + (categories ?? [])).map(Optional.some))
                .compactMap { $0 }
                .contains { $0.localizedCaseInsensitiveContains(filter) }
    }
}

extension AppState {
    var activeCatalogEntry: (entry: PluginCatalogEntry, marketplace: PluginMarketplace)? {
        guard surface == .plugins, showsPluginMarketplace, pluginHost.hasMarketplaceBrowser else {
            return nil
        }
        return selectedCatalogEntry
    }

    var selectedCatalogEntry: (entry: PluginCatalogEntry, marketplace: PluginMarketplace)? {
        guard let id = selectedCatalogEntryID else { return nil }
        for marketplace in pluginMarketplaces(for: pluginHost) {
            if let entry = marketplace.plugins.first(where: { marketplace.catalogID($0) == id }) {
                return (entry, marketplace)
            }
        }
        return nil
    }
}

extension AppState {
    var pluginActionsBusy: Bool { batchMutationInFlight || pluginManagement.planning }
}
