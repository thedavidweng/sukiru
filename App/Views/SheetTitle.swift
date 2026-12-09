import SwiftUI

/// A sheet's accessibility-tokened headline.
struct SheetTitle: View {
    let token: String
    let title: LocalizedStringKey

    var body: some View {
        HStack(spacing: 0) {
            AXToken(token: token)
            Text(title)
                .font(.headline)
        }
    }
}
