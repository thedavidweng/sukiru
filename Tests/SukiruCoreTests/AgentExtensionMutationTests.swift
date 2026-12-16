import Foundation
import Testing

@testable import SukiruCore

@Suite("Agent extension mutation descriptions")
struct AgentExtensionMutationTests {
    @Test("Merged removals share one file path in intent, display, and warning")
    func mergedRemovalsSharePath() throws {
        let tree = try TempTree()
        let path = try tree.file(
            "config.json", contents: #"{"mcpServers":{"a":{},"b":{},"c":{}}}"#)
        let merged = try AgentExtensionMutation.merged([
            try editCommand(path: path, action: "Remove", name: "a"),
            try editCommand(path: path, action: "Remove", name: "b"),
            try editCommand(path: path, action: "Remove", name: "c")
        ])
        let command = try #require(merged.first)
        let expected = "Remove a, b, c in " + path
        #expect(merged.count == 1)
        #expect(command.intent == expected)
        #expect(command.displayString == expected)
        #expect(
            command.warning?.hasPrefix(expected + AgentExtensionMutation.editWarningSuffix) == true)
        #expect(command.warning?.components(separatedBy: path).count == 2)
    }

    @Test("Merged verb groups are ordered and share the file path")
    func mergedVerbGroupsAreOrdered() throws {
        let tree = try TempTree()
        let path = try tree.file(
            "config.json",
            contents: #"{"mcpServers":{"on":{},"off":{"enabled":false},"a":{},"b":{}}}"#)
        let merged = try AgentExtensionMutation.merged([
            try editCommand(path: path, action: "Remove", name: "a"),
            try editCommand(path: path, action: "Enable", name: "off"),
            try editCommand(path: path, action: "Remove", name: "b"),
            try editCommand(path: path, action: "Disable", name: "on")
        ])
        let expected = "Disable on; Enable off; Remove a, b in " + path
        #expect(merged.first?.intent == expected)
        #expect(merged.first?.displayString == expected)
        #expect(merged.first?.warning?.components(separatedBy: path).count == 2)
    }

    private func editCommand(path: String, action: String, name: String) throws -> BatchCommand {
        let keys = ["mcpServers", name]
        let edit: AgentConfigEdit =
            action == "Remove"
            ? .jsonMember(keys: keys, value: nil)
            : .jsonMember(keys: keys + ["enabled"], value: action == "Disable" ? .bool(false) : nil)
        return try AgentExtensionMutation.editCommand(
            path: path, edits: [edit], intent: "\(action) \(name) in \(path)")
    }
}
