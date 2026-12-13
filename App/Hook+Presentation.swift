import SukiruCore
import SwiftUI

extension HookHealth {
    var title: LocalizedStringKey {
        switch self {
        case .observed: "Configured"
        case .brokenTarget: "Broken Target"
        case .leftover: "Leftover"
        case .externallyManaged: "Externally Managed"
        case .sourceManaged: "Source Managed"
        case .invalid: "Invalid Hook"
        case .unknown: "Unknown"
        }
    }
}

extension HookQueuedChange {
    var changeTitle: String {
        switch request.action {
        case "add": String(localized: "Add Hook")
        case "edit": String(localized: "Edit Hook")
        case "set-disable-all":
            if request.disableAllHooks == true {
                String(localized: "Disable All Hooks in This File")
            } else {
                String(localized: "Allow Hooks in This File")
            }
        case "set-hook-enabled":
            if request.enabled == true {
                String(localized: "Enable Hook")
            } else {
                String(localized: "Disable Hook")
            }
        case "remove-extension": String(localized: "Remove Extension")
        case "disable-extension": String(localized: "Disable Extension")
        case "enable-extension": String(localized: "Enable Extension")
        case "remove-leftovers": String(localized: "Source App Cleanup")
        default: String(localized: "Hook Cleanup")
        }
    }
}

extension JSONValue {
    var hookDisplayValue: String {
        switch self {
        case .string(let text): text
        case .bool(let flag): String(flag)
        case .int(let number): String(number)
        case .double(let number): String(number)
        case .null: "null"
        case .array(let values): "[" + values.map(\.hookDisplayValue).joined(separator: ", ") + "]"
        case .object(let fields):
            "{"
                + fields.keys.sorted().map { $0 + ": " + fields[$0]!.hookDisplayValue }
                .joined(separator: ", ") + "}"
        }
    }
}
