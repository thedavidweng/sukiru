import Foundation
import Testing

@testable import SukiruCore

@Suite("Core simplification regressions")
struct CoreSimplificationTests {
    @Test("Plain scalar apostrophes do not hide trailing comments")
    func plainScalarApostropheComment() throws {
        let value = try YAMLSubset.jsonValue(yaml: "key: owner's # note")
        #expect(value["key"] == .string("owner's"))
    }

    @Test("Flow sequence apostrophes are plain characters")
    func flowSequenceApostrophes() throws {
        let value = try YAMLSubset.jsonValue(yaml: "items: [owner's, other]")
        #expect(value["items"]?.arrayValue == [.string("owner's"), .string("other")])
    }

    @Test("Multiline flow collections scan plain and quoted apostrophes")
    func multilineFlowQuotes() throws {
        let value = try YAMLSubset.jsonValue(
            yaml: "items: [\n  owner's,\n  'bracket]',\n  other\n]")
        #expect(
            value["items"]?.arrayValue == [
                .string("owner's"), .string("bracket]"), .string("other")
            ])
    }

    @Test("Multiline compact flow mappings scan adjacent quoted values")
    func multilineCompactFlowMapping() throws {
        let value = try YAMLSubset.jsonValue(
            yaml: "items: {\n  \"quoted\":\"bracket]\",\n  plain: owner's\n}")
        #expect(value["items"]?["quoted"] == .string("bracket]"))
        #expect(value["items"]?["plain"] == .string("owner's"))
    }

    @Test("Plain mapping keys may contain apostrophes")
    func plainKeyApostrophe() throws {
        let value = try YAMLSubset.jsonValue(yaml: "owner's: tools")
        #expect(value["owner's"] == .string("tools"))
    }

    @Test("Quoted keys and scalars keep doubled quotes")
    func doubledQuotes() throws {
        let value = try YAMLSubset.jsonValue(yaml: "'owner''s': 'it''s'")
        #expect(value["owner's"] == .string("it's"))
    }

    @Test("A process ignoring SIGTERM is killed shortly after timeout")
    func sigtermIgnoringProcessTimesOut() {
        let runner = SystemCommandRunner(
            environment: SukiruEnvironment(reader: DictionaryEnvironmentReader([:])),
            timeout: 0.2)
        let started = Date()
        let outcome = runner.run(
            "/bin/sh", ["-c", "trap '' TERM; while :; do sleep 1; done"])
        #expect(outcome == nil)
        #expect(Date().timeIntervalSince(started) < 2)
    }
}
