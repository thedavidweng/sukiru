import SwiftUI

/// A queued change that removes itself from Pending Changes when clicked.
struct QueuedChangeButton: View {
    let title: String
    var token: String?
    var small = false
    var disabled = false
    let action: () -> Void

    var body: some View {
        Group {
            if small {
                button.controlSize(.small)
            } else {
                button
            }
        }
    }

    private var button: some View {
        Button(action: action) {
            Label(title, systemImage: "checkmark.circle.fill")
        }
        .disabled(disabled)
        .modifier(OptionalButtonToken(token: token, disabled: disabled))
        .help("Queued in Pending Changes. Click to remove it.")
    }
}

private struct OptionalButtonToken: ViewModifier {
    let token: String?
    let disabled: Bool

    func body(content: Content) -> some View {
        if let token {
            content.axButtonToken(token, disabled: disabled)
        } else {
            content
        }
    }
}
