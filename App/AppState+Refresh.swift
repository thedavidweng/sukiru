import Foundation
import SukiruCore

/// Cursor's marketplace page reads Cursor's own registrations and its official catalog. The
/// last read is painted from Sukiru's purgeable cache and then revalidated (ADR-0008).
enum CursorCatalogPhase {
    case idle
    case loading
    case loaded(CursorMarketplaceCatalog)
    case revalidating(CursorMarketplaceCatalog)

    var catalog: CursorMarketplaceCatalog? {
        switch self {
        case .loaded(let catalog), .revalidating(let catalog): catalog
        case .idle, .loading: nil
        }
    }

    var isReading: Bool {
        switch self {
        case .loading, .revalidating: true
        case .idle, .loaded: false
        }
    }
}

struct CursorCatalogState {
    var phase = CursorCatalogPhase.idle

    var marketplaces: [PluginMarketplace] { phase.catalog?.marketplaces ?? [] }
    var registrationsUnavailable: Bool { phase.catalog?.registrationsUnavailable ?? false }
    var officialUnavailable: Bool { phase.catalog?.officialUnavailable ?? false }
}

extension AppState {
    /// Refresh (toolbar and ⌘R): re-reads everything Sukiru shows from disk, the library
    /// and the batch history. On Cursor's marketplace page it also re-reads that page's two
    /// sources; a launch or a scan never does (ADR-0008).
    func refresh() {
        rescan()
        loadHistory()
        if surface == .plugins, showsPluginMarketplace, pluginHost == .cursor {
            loadCursorMarketplaces()
        }
    }

    /// What the Marketplace page shows for a host. Cursor's page lists only what Cursor
    /// registers; a cached catalog alone would read as the whole marketplace.
    func pluginMarketplaces(for host: PluginHost) -> [PluginMarketplace] {
        if host == .cursor { return cursorCatalog.marketplaces }
        return (report?.pluginInventory?.marketplaces ?? []).filter { $0.host == host }
    }

    /// Reads Cursor's account-level registrations and fetches the official catalog, when the
    /// user opens Cursor's marketplace page or refreshes it: the stored read paints first,
    /// then the fresh one replaces it.
    func loadCursorMarketplaces() {
        guard !cursorCatalog.phase.isReading else { return }
        cursorCatalog.phase =
            cursorCatalog.phase.catalog.map(CursorCatalogPhase.revalidating) ?? .loading
        let environment = Self.makeEnvironment(roots: projectRoots)
        Task.detached(priority: .userInitiated) { [weak self] in
            let loader = CursorMarketplaceLoader(environment: environment)
            let cached = await loader.cached()
            await MainActor.run { self?.beginCursorCatalog(cached) }
            let fresh = await loader.load()
            await MainActor.run { self?.finishCursorCatalog(fresh) }
        }
    }

    /// The stored read only shows progress when it has nothing to paint; a revalidation
    /// never flashes a spinner over the marketplaces already on screen.
    private func beginCursorCatalog(_ cached: CursorMarketplaceCatalog?) {
        if let cached {
            cursorCatalog.phase = .revalidating(cached)
        }
    }

    private func finishCursorCatalog(_ catalog: CursorMarketplaceCatalog) {
        cursorCatalog.phase = .loaded(catalog)
    }
}
