import SwiftUI

/// Shared plugin row chrome for installed plugins and marketplace listings.
struct PluginRowChrome<Status: View>: View {
    let logoAddress: String?
    let title: String
    let summary: String?
    let details: [String]
    @ViewBuilder let status: Status

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            PluginLogo(address: logoAddress, size: 28)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(verbatim: title)
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    status
                }
                if let summary {
                    Text(verbatim: summary)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .help(summary)
                }
                if !details.isEmpty {
                    Text(verbatim: details.joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }
}
