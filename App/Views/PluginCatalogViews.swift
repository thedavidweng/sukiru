import SukiruCore
import SwiftUI

/// One host's cached marketplace catalogs. Listing details come from the host's
/// cache, so a same-name installation is shown as a name match, not as provenance.
struct PluginCatalogList: View {
    @Environment(AppState.self) private var state
    let marketplaces: [PluginMarketplace]
    let filter: String

    var body: some View {
        @Bindable var state = state
        List(selection: $state.selectedCatalogEntryID) {
            if !readProblems.isEmpty || isReadingCursor {
                Section {
                    ForEach(readProblems, id: \.self) { problem in
                        Text(verbatim: problem)
                            .foregroundStyle(.secondary)
                    }
                    if isReadingCursor {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text("Reading Cursor's marketplaces…")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .accessibilityIdentifier("sukiru.plugins.marketplace.readState")
            }
            ForEach(
                marketplaces.filter {
                    filter.isEmpty || !state.catalogEntries(in: $0, filter: filter).isEmpty
                }
            ) { marketplace in
                let cachedClaude =
                    marketplace.host == .claude && marketplace.evidence == "cached-catalog"
                let showsEmpty =
                    filter.isEmpty || [.cursor, .antigravity].contains(marketplace.host)
                Section {
                    let visibleEntries = state.catalogEntries(in: marketplace, filter: filter)
                    ForEach(visibleEntries, id: \.name) { entry in
                        PluginCatalogRow(
                            entry: entry,
                            installation: state.catalogInstallation(for: entry, in: marketplace)
                        )
                        .tag(marketplace.catalogID(entry))
                    }
                    if marketplace.plugins.isEmpty, showsEmpty {
                        Text(emptyCatalogMessage(marketplace)).foregroundStyle(.secondary)
                    }
                } header: {
                    HStack(alignment: .firstTextBaseline) {
                        PluginCatalogHeading(marketplace: marketplace)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if marketplace.allowsMarketplaceActions {
                            Menu {
                                Button("Refresh Marketplace") {
                                    state.manageMarketplace(
                                        marketplace, action: "marketplace-refresh")
                                }
                                .accessibilityIdentifier(
                                    "sukiru.plugins.marketplace.marketplace-refresh.\(marketplace.id)"
                                )
                                .help("Preview an operation for this marketplace")
                                if marketplace.scope != "org", !cachedClaude {
                                    Button("Remove Marketplace") {
                                        state.manageMarketplace(
                                            marketplace, action: "marketplace-remove")
                                    }
                                    .accessibilityIdentifier(
                                        "sukiru.plugins.marketplace.marketplace-remove.\(marketplace.id)"
                                    )
                                    .help("Preview an operation for this marketplace")
                                }
                            } label: {
                                Label("Marketplace Actions", systemImage: "ellipsis.circle")
                            }
                            .menuStyle(.borderlessButton)
                            .menuIndicator(.hidden)
                            .labelStyle(.iconOnly)
                            .accessibilityIdentifier(
                                "sukiru.plugins.marketplace.actions.\(marketplace.id)"
                            )
                            .help("Preview an operation for this marketplace")
                            .fixedSize()
                        }
                    }
                }
            }
            if showsFilteredEmpty, !inspectionIssues.isEmpty {
                ContentUnavailableView.search(text: filter)
            }
            if !inspectionIssues.isEmpty {
                Section {
                    DisclosureGroup("Inspection Issues") {
                        ForEach(inspectionIssues, id: \.self) { issue in
                            VStack(alignment: .leading) {
                                Text(verbatim: UserFacingError.message(for: issue))
                                Text(verbatim: issue.path).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .accessibilityIdentifier("sukiru.plugins.inspectionIssues")
                    .help("Inspect plugin inventory errors")
                }
            }
        }
        .listStyle(.inset)
        .accessibilityIdentifier("sukiru.plugins.marketplace.list")
        .overlay {
            if marketplaces.isEmpty, state.pluginHost == .claude, inspectionIssues.isEmpty {
                ContentUnavailableView {
                    Label("No configured marketplaces", systemImage: "storefront")
                } actions: {
                    Button("Add Marketplace…") {
                        state.newPluginOperation(host: .claude, action: "marketplace-add")
                    }
                    .accessibilityIdentifier("sukiru.plugins.marketplace.add.empty")
                    .help("Preview registering a marketplace with this host")
                }
            } else if marketplaces.isEmpty, state.pluginHost == .codex, inspectionIssues.isEmpty {
                ContentUnavailableView {
                    Label("No configured marketplaces", systemImage: "storefront")
                } description: {
                    Text("Add a local catalog or a Git marketplace to Codex.")
                }
            } else if marketplaces.isEmpty, state.pluginHost == .droid, inspectionIssues.isEmpty {
                ContentUnavailableView {
                    Label("No marketplaces", systemImage: "storefront")
                } description: {
                    Text("Add a marketplace to Droid; Sukiru lists the catalogs Droid has fetched.")
                } actions: {
                    Button("Add Factory Plugins…") { state.addFactoryMarketplace() }
                        .disabled(state.pluginActionsBusy)
                        .accessibilityIdentifier("sukiru.plugins.marketplace.add.official")
                        .help("Preview registering Factory's official marketplace")
                }
            } else if marketplaces.isEmpty, inspectionIssues.isEmpty, !isReadingCursor {
                ContentUnavailableView {
                    Label("No cached marketplace catalog", systemImage: "storefront")
                } description: {
                    if state.pluginHost == .antigravity {
                        Text("Manage marketplaces in Antigravity.")
                    } else {
                        Text("Refresh to list the marketplaces Cursor has registered.")
                    }
                }
            } else if showsFilteredEmpty, inspectionIssues.isEmpty {
                ContentUnavailableView.search(text: filter)
            }
        }
        .onChange(of: marketplaces) { _, visible in
            guard let selected = state.selectedCatalogEntryID else { return }
            if !visible.contains(where: { market in
                market.plugins.contains { market.catalogID($0) == selected && $0.matches(filter) }
            }) {
                state.selectedCatalogEntryID = nil
            }
        }
    }

    private func emptyCatalogMessage(_ marketplace: PluginMarketplace) -> LocalizedStringKey {
        if marketplace.host == .cursor {
            return marketplace.isCursorRegistration && marketplace.path == nil
                ? "Not cached" : "The cached catalog has no listings"
        }
        switch marketplace.catalogState {
        case "unverified":
            return marketplace.host == .codex && marketplace.scope == "user"
                ? "Refresh Marketplace to verify the cached source."
                : "Catalog source could not be verified"
        case "unreadable": return "Catalog could not be read"
        case "not-fetched": return "Not fetched by Droid yet"
        case "missing": return "Catalog not found"
        default:
            if marketplace.host == .codex, marketplace.catalogState != "available" {
                return "Catalog not found"
            }
            return "No locally cached plugins"
        }
    }

}

extension PluginCatalogList {
    fileprivate var showsFilteredEmpty: Bool {
        !filter.isEmpty
            && marketplaces.allSatisfy { state.catalogEntries(in: $0, filter: filter).isEmpty }
    }

    fileprivate var inspectionIssues: [PluginInventoryIssue] {
        state.pluginMarketplaceIssues(for: state.pluginHost)
    }

    /// The page states what an explicit Refresh could not read rather than showing the
    /// part that answered as if it were the whole list.
    fileprivate var readProblems: [String] {
        state.pluginHost == .cursor ? state.cursorCatalogReadProblems() : []
    }

    fileprivate var isReadingCursor: Bool {
        {
            if case .loading = state.cursorCatalog.phase { return state.pluginHost == .cursor }
            return false
        }()
    }
}

private struct PluginCatalogRow: View {
    let entry: PluginCatalogEntry
    let installation: PluginCatalogInstallation?

    var body: some View {
        PluginRowChrome(
            logoAddress: entry.logo, title: entry.title, summary: entry.summary,
            details: [entry.categories?.joined(separator: ", "), entry.version].compactMap { $0 }
        ) {
            status
        }
        .accessibilityIdentifier("sukiru.plugins.marketplace.row.\(entry.name)")
    }

    @ViewBuilder
    private var status: some View {
        switch installation {
        case .installed(let help):
            if let help {
                installed.help(help)
            } else {
                installed
            }
        case .configured:
            Text("Configured reference")
                .font(.caption)
                .foregroundStyle(.secondary)
        case nil:
            EmptyView()
        }
    }

    private var installed: Text {
        Text("Installed")
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}
