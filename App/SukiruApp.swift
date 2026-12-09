import AppKit
import SukiruCore
import SwiftUI

@main
struct SukiruApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var state = AppState()
    @State private var updater = AppUpdater()

    init() {
        // Plugin icons and Cursor's catalog stay on disk, so a later launch paints them
        // without the network. The caps keep that cache from growing with browsing.
        URLCache.shared = URLCache(
            memoryCapacity: 8 * 1024 * 1024, diskCapacity: 32 * 1024 * 1024,
            directory: URL(fileURLWithPath: NSHomeDirectory())
                .appending(path: "Library/Caches/app.sukiru"))
    }

    var body: some Scene {
        WindowGroup("Sukiru") {
            RootView()
                .environment(state)
                .frame(minWidth: 940, idealWidth: 1120, minHeight: 540, idealHeight: 680)
                .onAppear { state.start() }
        }
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Sukiru") {
                    NSApp.orderFrontStandardAboutPanel(options: [.credits: Self.aboutCredits])
                }
                Button("Check for Sukiru Updates…") {
                    updater.checkForUpdates()
                }
                .disabled(!updater.canCheckForUpdates)
            }
            SidebarCommands()
            LibraryCommands(state: state)
            DiscoverCommands(state: state)
            PluginCommands(state: state)
            RepairCommands(state: state)
        }
        // The standard macOS Settings scene (⌘,): settings live in their own
        // window like any native app, not in the sidebar.
        Settings {
            SettingsView()
                .environment(state)
                .environment(updater)
        }
    }

    /// The standard About panel takes name, icon, version, and copyright from
    /// Info.plist; the credits add only the project homepage.
    private static var aboutCredits: NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        return NSAttributedString(
            string: "github.com/thedavidweng/sukiru",
            attributes: [
                .link: "https://github.com/thedavidweng/sukiru",
                .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
                .paragraphStyle: paragraph
            ])
    }

}

private struct PluginCommands: Commands {
    let state: AppState

    var body: some Commands {
        CommandMenu("Plugins") {
            Button("Add Marketplace…") {
                state.newPluginOperation(host: state.pluginHost, action: "marketplace-add")
            }
            .keyboardShortcut("m", modifiers: [.command, .control])
            .disabled(
                state.surface != .plugins || !state.pluginHost.managesMarketplaces
                    || state.pluginActionsBusy)
            Button {
                if let selected = state.activeCatalogEntry {
                    state.manageCatalogEntry(selected.entry, marketplace: selected.marketplace)
                }
            } label: {
                if state.pluginHost == .cursor {
                    Text("Instructions for Cursor…")
                } else {
                    Text("Install from Marketplace…")
                }
            }
            .keyboardShortcut("i", modifiers: [.command, .control])
            .disabled(state.activeCatalogEntry == nil || state.pluginActionsBusy)
            Button("Refresh Marketplace") {
                if let selected = state.activeCatalogEntry {
                    state.manageMarketplace(selected.marketplace, action: "marketplace-refresh")
                }
            }
            .keyboardShortcut("r", modifiers: [.command, .control])
            .disabled(
                state.pluginActionsBusy
                    || state.activeCatalogEntry?.marketplace.allowsMarketplaceActions != true)
            Button("Remove Marketplace") {
                if let selected = state.activeCatalogEntry {
                    state.manageMarketplace(selected.marketplace, action: "marketplace-remove")
                }
            }
            .keyboardShortcut(.delete, modifiers: [.command, .control])
            .disabled(
                state.pluginActionsBusy
                    || state.activeCatalogEntry?.marketplace.allowsMarketplaceActions != true
                    || state.activeCatalogEntry?.marketplace.scope == "org")
            Menu("Marketplaces") {
                ForEach(
                    state.pluginMarketplaces(for: state.pluginHost).filter {
                        $0.allowsMarketplaceActions
                    }
                ) { marketplace in
                    Menu("\(marketplace.name) - \(marketplace.scopeRoot)") {
                        Button("Refresh Marketplace") {
                            state.manageMarketplace(marketplace, action: "marketplace-refresh")
                        }
                        if marketplace.scope != "org" {
                            Button("Remove Marketplace") {
                                state.manageMarketplace(marketplace, action: "marketplace-remove")
                            }
                        }
                    }
                }
            }
            .disabled(state.surface != .plugins || state.pluginActionsBusy)
        }
    }
}

/// Launching the built binary directly (Scripts/run-app.sh, never `open`) does
/// not go through LaunchServices, so the process starts as an unactivated
/// accessory. Without an explicit regular activation policy the window never
/// becomes an accessibility window and computer-use AX reads stay blocked.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
