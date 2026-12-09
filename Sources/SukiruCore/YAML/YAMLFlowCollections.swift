import Foundation

extension InlineScanner {
    /// Parses a flow mapping/sequence at the cursor.
    mutating func parseFlow() throws -> YAMLNode {
        guard !atEnd else { throw YAMLError("expected a flow collection") }
        if text[index] == "[" {
            return try parseFlowSequence()
        }
        if text[index] == "{" {
            return try parseFlowMapping()
        }
        throw YAMLError("expected a flow collection")
    }

    private mutating func parseFlowSequence() throws -> YAMLNode {
        index = text.index(after: index)
        var items: [YAMLNode] = []
        skipSpaces()
        if consumeIf("]") {
            return .sequence(items)
        }
        while true {
            skipSpaces()
            items.append(try parseFlowValue())
            skipSpaces()
            guard !atEnd else { throw YAMLError("unterminated flow sequence") }
            if consumeIf(",") {
                continue
            }
            if consumeIf("]") {
                return .sequence(items)
            }
            throw YAMLError("expected `,` or `]` in flow sequence")
        }
    }

    private mutating func parseFlowMapping() throws -> YAMLNode {
        index = text.index(after: index)
        var pairs: [YAMLPair] = []
        skipSpaces()
        if consumeIf("}") {
            return .mapping(YAMLMapping(pairs))
        }
        while true {
            skipSpaces()
            let quotedKey = !atEnd && (text[index] == "\"" || text[index] == "'")
            let key = try parseFlowValue()
            skipSpaces()
            guard !atEnd, text[index] == ":" else {
                throw YAMLError("expected `:` in flow mapping")
            }
            if !quotedKey {
                try checkColonSeparation()
            }
            index = text.index(after: index)
            skipSpaces()
            let value = try parseFlowValue()
            pairs.append(YAMLPair(key: key, value: value))
            skipSpaces()
            guard !atEnd else { throw YAMLError("unterminated flow mapping") }
            if consumeIf(",") {
                continue
            }
            if consumeIf("}") {
                return .mapping(YAMLMapping(pairs))
            }
            throw YAMLError("expected `,` or `}` in flow mapping")
        }
    }

    /// Consumes `char` at the cursor when present.
    private mutating func consumeIf(_ char: Character) -> Bool {
        guard !atEnd, text[index] == char else { return false }
        index = text.index(after: index)
        return true
    }

    /// Plain flow keys require separation after `:`; quoted keys permit JSON adjacency.
    private func checkColonSeparation() throws {
        let afterColon = text.index(after: index)
        guard afterColon < text.endIndex else { return }
        let next = text[afterColon]
        let separated = next == " " || next == "\t" || next == "\n"
        let isBracket = next == "," || next == "}" || next == "]"
        if !separated, !isBracket {
            throw YAMLError("expected separation after `:` in flow mapping")
        }
    }

    mutating func parseFlowValue() throws -> YAMLNode {
        skipSpaces()
        guard !atEnd else { throw YAMLError("expected a value") }
        let char = text[index]
        if char == "'" || char == "\"" {
            guard let node = try parseQuoted(balanceRequired: true) else {
                throw YAMLError("unterminated quoted scalar")
            }
            return node
        }
        if char == "[" || char == "{" {
            return try parseFlow()
        }
        if char == "&" || char == "*" || char == "!" {
            return try parseFlowPrefixed()
        }
        if char == "|" || char == ">" {
            throw YAMLError("unsupported flow construct starting with `\(char)`")
        }
        return try parseFlowPlain()
    }

    /// Anchor, alias or explicit tag inside flow.
    private mutating func parseFlowPrefixed() throws -> YAMLNode {
        let char = text[index]
        if char == "*" {
            return .scalar(YAMLScalar(try flowName(), tag: YAMLTag("__alias__")))
        }
        if char == "&" {
            let name = try flowName()
            let node = try parseFlowValue()
            anchorValues[name] = node
            return node
        }
        // `!!tag` (or lone `!` = non-specific, resolve normally).
        if remainder.hasPrefix("!!") {
            let (tag, rest) = try YAMLExplicitTag.parse(from: remainder)
            advancePast(text: text, remainder: remainder, rest: rest)
            skipSpaces()
            if !atEnd, text[index] == "&" {
                let name = try flowName()
                skipSpaces()
                let node = try parseFlowValue()
                let tagged = try YAMLExplicitTag.apply(tag, to: node)
                anchorValues[name] = tagged
                return tagged
            }
            let node = try parseFlowValue()
            return try YAMLExplicitTag.apply(tag, to: node)
        }
        index = text.index(after: index)
        return try parseFlowValue()
    }

    /// Reads an anchor/alias name at the cursor and advances past it.
    private mutating func flowName() throws -> String {
        // Caller guarantees cursor is on `&` or `*`.
        var name = ""
        var cursor = text.index(after: index)
        while cursor < text.endIndex {
            let char = text[cursor]
            let valid = char.isLetter || char.isNumber || char == "_" || char == "-"
            guard valid else { break }
            name.append(char)
            cursor = text.index(after: cursor)
        }
        guard !name.isEmpty else {
            throw YAMLError("invalid anchor or alias")
        }
        index = cursor
        return name
    }

    /// Repositions past a tag token given the pre/post remainders.
    private mutating func advancePast(text: String, remainder: String, rest: String) {
        let consumed = remainder.count - rest.count
        index = text.index(index, offsetBy: consumed)
    }

    /// Plain scalar: up to `,`, `]`, `}`, ` #` comment, or `: ` boundary.
    private mutating func parseFlowPlain() throws -> YAMLNode {
        var raw = ""
        var cursor = index
        while cursor < text.endIndex {
            let char = text[cursor]
            if char == "," || char == "[" || char == "]" || char == "{" || char == "}" {
                break
            }
            if char == ":" {
                let next = yamlCharacter(in: text, after: cursor)
                let follows = next == " " || next == "\t"
                let closes = next == "\n" || next == ","
                let shuts = next == "}" || next == "]"
                if next == nil || follows || closes || shuts {
                    break
                }
                raw.append(char)
            } else if char == "#", !raw.isEmpty {
                let last = raw.last!
                if last == " " || last == "\t" {
                    break
                }
                raw.append(char)
            } else if char == "\n" {
                raw.append(" ")
            } else {
                raw.append(char)
            }
            cursor = text.index(after: cursor)
        }
        index = cursor
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        let tag = YAMLTagResolution.resolve(plain: trimmed)
        return .scalar(YAMLScalar(trimmed, tag: tag))
    }
}
