import SukiruCore
import SwiftUI

/// The host-presence section of the Library detail pane,
/// carrying `sukiru.library.detail.hosts` on its header and
/// `sukiru.library.detail.host.<hostID>` on each row.
struct LibraryHostsSection: View {
    @Environment(AppState.self) private var state

    let skill: Skill
    let entries: [SkillHostEntry]

    var body: some View {
        let installed = entries.filter(\.installed)
        let leftovers = entries.filter { !$0.installed }
        let targets = state.linkTargets(for: skill)
        Section {
            if skill.placements.contains(where: \.internal) {
                Text("Internal skill, hidden from host-facing listings.")
                    .foregroundStyle(.secondary)
            }
            if entries.isEmpty {
                Text("No host sees this skill.")
                    .foregroundStyle(.secondary)
            }
            if !installed.isEmpty {
                grid(installed)
            }
            // Copies in folders of agents that are not installed are never
            // read; folding them away keeps the agents that really read the
            // skill in front.
            if !leftovers.isEmpty {
                DisclosureGroup {
                    grid(leftovers)
                } label: {
                    Text("Agents not installed on this Mac")
                        .foregroundStyle(.secondary)
                        .badge(leftovers.count)
                }
            }
            if !targets.isEmpty {
                linkRow(targets)
            }
        } header: {
            TokenSectionHeader(
                token: "sukiru.library.detail.hosts", title: "Hosts",
                count: installed.isEmpty ? nil : installed.count
            )
        }
    }

    /// Deployment, not repair: an agent that reads a different subset of the
    /// shared store is a choice, so this is a user-initiated action instead
    /// of a Problem.
    private func linkRow(_ targets: [HostLinkTarget]) -> some View {
        HStack {
            Text("Some installed agents do not see this skill.")
                .foregroundStyle(.secondary)
            Spacer()
            Menu("Link into Agent…") {
                ForEach(targets, id: \.skillsRoot) { target in
                    Button(target.displayName) {
                        state.linkSkill(skill, into: target.hostID)
                    }
                }
            }
            .fixedSize()
            .help("Create a link to the shared copy in the agent's global skills folder")
            .disabled(state.batchMutationInFlight)
        }
    }

    private func grid(_ entries: [SkillHostEntry]) -> some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 150), spacing: 12, alignment: .leading)],
            alignment: .leading, spacing: 10
        ) {
            ForEach(entries, id: \.workspaceID) { entry in
                cell(entry)
            }
        }
        .padding(.vertical, 4)
    }

    private func cell(_ entry: SkillHostEntry) -> some View {
        HStack(spacing: 8) {
            Color.clear
                .frame(width: 16, height: 16)
                .overlay { AgentLogo(hostID: entry.hostID, size: 16) }
            HStack(spacing: 0) {
                AXToken(token: "sukiru.library.detail.host.\(entry.hostID)")
                Text(entry.displayName)
                    .lineLimit(1)
                    .foregroundStyle(entry.installed ? .primary : .secondary)
            }
        }
        .accessibilityElement(children: .contain)
    }

}
