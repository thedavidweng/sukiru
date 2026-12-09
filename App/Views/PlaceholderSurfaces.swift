import SwiftUI

/// Shared empty state for surfaces without content.
struct SurfacePlaceholder: View {
    let token: String
    let icon: String
    let title: LocalizedStringKey
    let explanation: LocalizedStringKey

    var body: some View {
        ContentUnavailableView {
            HStack(spacing: 0) {
                AXToken(token: token)
                Label(title, systemImage: icon)
            }
        } description: {
            Text(explanation)
        }
    }
}

/// Shared progress state for surfaces reading their content.
struct SurfaceLoadingState: View {
    let token: String
    let title: LocalizedStringKey

    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.large)
            HStack(spacing: 0) {
                AXToken(token: token)
                Text(title)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Shared failure state for surfaces whose load did not complete.
struct SurfaceFailureState: View {
    let token: String
    let title: LocalizedStringKey
    let message: String

    var body: some View {
        ContentUnavailableView {
            HStack(spacing: 0) {
                AXToken(token: token)
                Label(title, systemImage: "exclamationmark.triangle")
            }
        } description: {
            Text(message)
        }
    }
}
