import SukiruCore
import SwiftUI

struct DiscoverCommands: Commands {
    let state: AppState

    var body: some Commands {
        // The search/install flow, keyboard-operable: the
        // search field's onSubmit (Return in the field) runs the query;
        // ⌘K re-runs the current query from anywhere, ⌘⇧I opens the
        // installer-choice sheet for the selected result.
        CommandMenu("Discover") {
            Button("Run Search") {
                state.performSearch()
            }
            .keyboardShortcut("k", modifiers: .command)
            .disabled(
                state.searchQuery.allSatisfy(\.isWhitespace) && state.searchOwner == nil)
            Button("Install Selected Skills…") {
                state.presentInstallSheet()
            }
            .keyboardShortcut("i", modifiers: [.command, .shift])
            .disabled(!state.canInstallSelectedSearchResults)
            Button("Install from Repository…") {
                state.presentRepositoryInstallSheet()
            }
            .keyboardShortcut("i", modifiers: [.command, .option])
        }
    }
}
