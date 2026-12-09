import Foundation
import Testing

@testable import SukiruCore

@Suite("Plugin and hook simplification")
struct PluginHookSimplificationTests {
    private func environment(home: String, xdg: String) -> SukiruEnvironment {
        SukiruEnvironment(
            reader: DictionaryEnvironmentReader([
                SukiruEnvironment.sukiruHomeKey: home,
                SukiruEnvironment.xdgConfigHomeKey: xdg
            ]))
    }

    @Test("OpenCode plugin discovery honors the Sukiru XDG config override")
    func openCodePluginsHonorXDGOverride() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        let xdg = try tree.dir("xdg")
        try tree.file("xdg/opencode/opencode.json", contents: #"{"plugin":["chosen-package"]}"#)
        try tree.file(
            "home/.config/opencode/opencode.json", contents: #"{"plugin":["fallback-package"]}"#)
        var issues: [SukiruCore.Issue] = []
        let installations = PluginInventoryReader(environment: environment(home: home, xdg: xdg))
            .readOpenCode(roots: [], scope: .user, issues: &issues)
        #expect(installations.map(\.identifier) == ["chosen-package"])
        #expect(issues.isEmpty)
    }

    @Test("OpenCode extension discovery honors the Sukiru XDG config override")
    func openCodeExtensionsHonorXDGOverride() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        let xdg = try tree.dir("xdg")
        let chosen = try tree.file("xdg/opencode/plugins/chosen.ts", contents: "// chosen")
        let fallback = try tree.file(
            "home/.config/opencode/plugins/fallback.ts", contents: "// fallback")
        let inventory = AgentExtensionReader(environment: environment(home: home, xdg: xdg)).read()
        let paths = inventory.extensions.filter { $0.host == .opencode }.map(\.path)
        #expect(paths.contains(chosen))
        #expect(!paths.contains(fallback))
    }

    @Test("Muse hook discovery honors the Sukiru XDG config override")
    func museHooksHonorXDGOverride() throws {
        let tree = try TempTree()
        let home = try tree.dir("home")
        let xdg = try tree.dir("xdg")
        try tree.file("xdg/muse/settings.json", contents: #"{"managed_hooks_path":"managed.json"}"#)
        try tree.file(
            "xdg/muse/managed.json",
            contents:
                #"{"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"chosen"}]}]}}"#)
        try tree.file(
            "home/.config/muse/settings.json", contents: #"{"managed_hooks_path":"managed.json"}"#)
        try tree.file(
            "home/.config/muse/managed.json",
            contents:
                #"{"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"fallback"}]}]}}"#
        )
        let environment = environment(home: home, xdg: xdg)
        let inventory = HookInventoryReader(environment: environment).read(
            ScanRequest(scope: .user),
            plugins: PluginInventory(installations: [], marketplaces: [], issues: []))
        let commands = inventory.hooks.compactMap { $0.details["command"]?.stringValue }
        #expect(commands == ["chosen"])
    }

    @Test("Path containment follows symlinked roots inside the boundary")
    func symlinkedRootContainment() throws {
        let tree = try TempTree()
        let actual = try tree.dir("actual")
        let child = try tree.file("actual/child.txt", contents: "x")
        let link = try tree.symlink("linked", to: actual)
        #expect(PathContainment.contains(child, in: link))
    }

    @Test("Path containment rejects a symlinked child escaping its root")
    func symlinkedChildEscapeIsRejected() throws {
        let tree = try TempTree()
        let root = try tree.dir("root")
        let outside = try tree.file("outside.txt", contents: "x")
        let escape = try tree.symlink("root/escape", to: outside)
        #expect(!PathContainment.contains(escape, in: root))
    }

    @Test("Path containment accepts equality and rejects sibling prefixes")
    func equalityAndSiblingPrefix() throws {
        let tree = try TempTree()
        let root = try tree.dir("plugin")
        let sibling = try tree.dir("plugin2")
        #expect(PathContainment.contains(root, in: root))
        #expect(!PathContainment.contains(sibling, in: root))
    }
}
