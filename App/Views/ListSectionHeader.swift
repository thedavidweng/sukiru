import SwiftUI

private enum SectionHeaderStyle {
    case form
    case list
}

/// Shared section-header chrome, with the native density each container expects.
private struct SectionHeader<Title: View>: View {
    let style: SectionHeaderStyle
    let token: String?
    let title: Title
    let count: Int?

    var body: some View {
        switch style {
        case .form:
            HStack(spacing: 0) {
                if let token {
                    AXToken(token: token)
                }
                title
                if let count {
                    Spacer(minLength: 8)
                    countText(count)
                }
            }
            .accessibilityElement(children: .contain)
        case .list:
            HStack(spacing: 6) {
                title
                    .lineLimit(1)
                Spacer(minLength: 8)
                if let count {
                    countText(count)
                        .font(.caption)
                }
            }
        }
    }

    private func countText(_ count: Int) -> Text {
        Text(count, format: .number)
            .monospacedDigit()
            .foregroundStyle(.secondary)
    }
}

/// A list group's header: its scope or folder name, with the item count trailing.
/// Every list that groups items uses it, so a header reads the same on each surface.
struct ListSectionHeader<Title: View>: View {
    let title: Title
    let count: Int

    var body: some View {
        SectionHeader(style: .list, token: nil, title: title, count: count)
    }
}

/// A Form section header: the accessibility token carrier, localized title,
/// and optional trailing count.
struct TokenSectionHeader: View {
    let token: String?
    let title: LocalizedStringKey
    var count: Int?

    var body: some View {
        SectionHeader(style: .form, token: token, title: Text(title), count: count)
    }
}
