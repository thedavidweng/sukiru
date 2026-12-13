import Foundation

struct HookRequest: Sendable {
    struct Edit: Sendable {
        let hookID: String?
        let matcher: String?
        let handler: HookHandlerSpec?
    }

    enum Operation: Sendable {
        case remove(hookID: String?)
        case producerCleanup(producer: String?, sweep: Bool)
        case extensionChange(extensionID: String?, action: ExtensionAction)
        case disableProducer(producer: String?)
        case add(
            host: HookHost?, scope: String?, scopeRoot: String?, event: String?,
            matcher: String?, handler: HookHandlerSpec?)
        case edit(Edit)
        case setDisableAll(path: String?, disableAllHooks: Bool?)
        case setHookEnabled(hookID: String?, enabled: Bool?)
        case unsupported
    }

    let wire: HookCleanupRequest
    let operation: Operation

    init(_ wire: HookCleanupRequest) {
        self.wire = wire
        switch wire.action {
        case "remove":
            operation = .remove(hookID: wire.hookID)
        case "remove-leftovers", HookCleanupPlanner.sweepAction:
            operation = .producerCleanup(
                producer: wire.producer, sweep: wire.action == HookCleanupPlanner.sweepAction)
        case "remove-extension", "disable-extension", "enable-extension":
            let verb = String(wire.action.dropLast("-extension".count))
            operation = .extensionChange(
                extensionID: wire.extensionID, action: ExtensionAction(rawValue: verb) ?? .remove)
        case "disable-producer":
            operation = .disableProducer(producer: wire.producer)
        case "add":
            operation = .add(
                host: wire.host, scope: wire.scope, scopeRoot: wire.scopeRoot,
                event: wire.event, matcher: wire.matcher, handler: wire.handler)
        case "edit":
            operation = .edit(
                Edit(hookID: wire.hookID, matcher: wire.matcher, handler: wire.handler))
        case "set-disable-all":
            operation = .setDisableAll(path: wire.path, disableAllHooks: wire.disableAllHooks)
        case "set-hook-enabled":
            operation = .setHookEnabled(hookID: wire.hookID, enabled: wire.enabled)
        default:
            operation = .unsupported
        }
    }
}
