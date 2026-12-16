import Foundation

extension HookCleanupPlanner {
    struct ExtensionChange {
        let item: AgentExtension
        let action: ExtensionAction
        var key: String { item.id + "#" + action.rawValue }
    }

    struct Selection {
        var hooks: [AgentHook] = []
        var instructions: [String] = []
        var disableOrca = false
        var edits: [HookRequest] = []
        var extensions: [ExtensionChange] = []
        /// Absent producers whose whole helper boundary is swept of unreferenced files.
        var sweptProducers: Set<String> = []
    }

    func select(
        _ requests: [HookRequest], inventory: HookInventory,
        extensions: ExtensionInventory
    ) throws -> Selection {
        var selection = Selection()
        for request in requests {
            switch request.operation {
            case .remove(let hookID):
                try selectRemoval(hookID, inventory: inventory, into: &selection)
            case .extensionChange(let extensionID, let action):
                try selectExtension(
                    extensionID, action: action, extensions: extensions, into: &selection)
            case .producerCleanup(let producer, let sweep):
                try selectProducerCleanup(
                    producer, sweep: sweep, inventory: inventory, extensions: extensions,
                    into: &selection)
            case .disableProducer(let producer):
                guard producer == "Orca",
                    inventory.hooks.contains(where: {
                        $0.attribution.producer == "Orca" && $0.attribution.producerPresent == true
                            && $0.source.writable
                    }), orcaDisableAvailable
                else {
                    throw HookError("Orca's supported disable command is not available")
                }
                selection.disableOrca = true
            case .add, .edit, .setDisableAll, .setHookEnabled:
                selection.edits.append(request)
            case .unsupported:
                throw HookError("Unsupported hook cleanup action")
            }
        }
        return selection
    }

    private func selectExtension(
        _ extensionID: String?, action: ExtensionAction, extensions: ExtensionInventory,
        into selection: inout Selection
    ) throws {
        guard let item = extensions.extensions.first(where: { $0.id == extensionID }) else {
            throw HookError("Extension no longer exists; rescan and replan")
        }
        selection.extensions.append(ExtensionChange(item: item, action: action))
    }

    /// Leftovers of an absent producer or a helper-boundary sweep.
    private func selectProducerCleanup(
        _ producer: String?, sweep: Bool, inventory: HookInventory,
        extensions: ExtensionInventory, into selection: inout Selection
    ) throws {
        guard let producer, ["Muxy", "Orca"].contains(producer) else {
            throw HookError("Choose an evidenced producer")
        }
        let absent = !producerInstalled(producer)
        if sweep {
            guard absent else { throw HookError("Helper sweeps apply to absent producers only") }
            selection.sweptProducers.insert(producer)
            return
        }
        selection.hooks += inventory.hooks.filter {
            $0.attribution.producer == producer && $0.health == .leftover && $0.canRemove
                && $0.attribution.producerPresent == false
        }
        if absent {
            selection.extensions += extensions.extensions.filter { $0.producer == producer }
                .map { ExtensionChange(item: $0, action: .remove) }
            selection.sweptProducers.insert(producer)
        }
    }

    private func selectRemoval(
        _ hookID: String?, inventory: HookInventory, into selection: inout Selection
    ) throws {
        guard let hook = inventory.hooks.first(where: { $0.id == hookID }) else {
            throw HookError("Hook no longer exists; rescan and replan")
        }
        guard hook.canRemove else {
            selection.instructions.append(
                "\(hook.event): inspect the managing source \(hook.source.managingSource ?? hook.source.path). "
                    + "Independent removal is unavailable."
            )
            return
        }
        let installedOrca =
            hook.attribution.producer == "Orca"
            && hook.attribution.producerPresent == true
        if installedOrca && orcaDisableAvailable {
            selection.instructions.append(
                "Orca manages this hook. Review disable-producer for Orca; "
                    + "it disables agent hooks across hosts."
            )
        } else {
            selection.hooks.append(hook)
        }
    }
}

extension HookCleanupPlanner {
    /// Hosts whose entries of the named server the same batch removes.
    static func removedHosts(
        of name: String, in changes: [ExtensionChange]
    ) -> Set<ExtensionHost> {
        Set(changes.filter { $0.action == .remove && $0.item.name == name }.map(\.item.host))
    }
}
