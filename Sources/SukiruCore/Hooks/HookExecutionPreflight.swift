import Foundation

enum HookExecutionPreflight {
    /// Reconstruct the allowed structural removals, including helper reference checks,
    /// without replacing the reviewed commands or relocating any structural identity.
    static func validate(_ batch: CommandBatch, environment: SukiruEnvironment) throws {
        let mutations = batch.commands.filter { command in
            switch command.fileOperation {
            case .replaceHookSource, .deleteHookHelper: true
            default: false
            }
        }
        guard !mutations.isEmpty else { return }
        let plugins = PluginInventoryReader(environment: environment).read(ScanRequest())
        let inventory = HookInventoryReader(environment: environment).read(
            ScanRequest(), plugins: plugins)
        let ids = Set(batch.findingRefs.filter { $0.ruleID == "hook-cleanup" }.map(\.findingID))
        let edits = try batch.findingRefs.filter { $0.ruleID == HookCleanupPlanner.editRuleID }
            .map {
                try JSONDecoder().decode(HookCleanupRequest.self, from: Data($0.findingID.utf8))
            }
        let sweeps = batch.findingRefs.filter { $0.ruleID == HookCleanupPlanner.sweepRuleID }.map {
            HookCleanupRequest(action: HookCleanupPlanner.sweepAction, producer: $0.findingID)
        }
        // MCP removals can share a file with a hook removal (Gemini settings.json), and the
        // planner folds both into one replacement, so replan them together.
        let extensionRequests = batch.findingRefs.filter { $0.ruleID == "extension-cleanup" }.map {
            HookCleanupRequest(action: "remove-extension", extensionID: $0.findingID)
        }
        let requests =
            inventory.hooks.filter { ids.contains($0.id) }.map {
                HookCleanupRequest(hookID: $0.id)
            } + edits + sweeps + extensionRequests
        let extensions =
            extensionRequests.isEmpty && !edits.contains { $0.extensionID != nil }
            ? ExtensionInventory(extensions: [])
            : AgentExtensionReader(environment: environment).read()
        let allowed = try HookCleanupPlanner(environment: environment).plan(
            requests: requests, inventory: inventory, extensions: extensions)
        for mutation in mutations {
            guard let expected = allowed.batch.commands.first(where: { $0.argv == mutation.argv }),
                mutation.captureRoots == expected.captureRoots,
                mutation.hookPreconditions == expected.hookPreconditions,
                mutation.dangerFlags == expected.dangerFlags,
                mutation.owningCLI == .file
            else {
                throw HookError(
                    "Hook cleanup no longer matches the reviewed definitions or helper references. Rescan and replan."
                )
            }
        }
    }
}
