import Foundation

func yamlCharacter(in text: String, after cursor: String.Index) -> Character? {
    let next = text.index(after: cursor)
    guard next < text.endIndex else { return nil }
    return text[next]
}

enum YAMLExplicitTag {
    static func parse(from text: String, line: Int? = nil) throws -> (YAMLTag, String) {
        var name = ""
        var cursor = text.index(text.startIndex, offsetBy: 2)
        while cursor < text.endIndex {
            let char = text[cursor]
            let valid = char.isLetter || char.isNumber || char == "-" || char == "_"
            guard valid else { break }
            name.append(char)
            cursor = text.index(after: cursor)
        }
        let rest = String(text[cursor...]).trimmingCharacters(in: .whitespaces)
        switch name {
        case "str": return (.str, rest)
        case "bool": return (.bool, rest)
        case "int": return (.int, rest)
        case "float": return (.float, rest)
        case "null": return (.null, rest)
        case "seq": return (.seq, rest)
        case "map": return (.map, rest)
        default:
            let prefix = line.map { "line \($0): " } ?? ""
            throw YAMLError(prefix + "unsupported tag !!\(name)")
        }
    }

    static func apply(_ tag: YAMLTag, to node: YAMLNode) throws -> YAMLNode {
        switch node {
        case .scalar(let scalar):
            if tag == .bool {
                let valid = YAMLTagResolution.boolNames.contains(scalar.string)
                if !valid {
                    throw YAMLError("invalid !!bool value: \(scalar.string)")
                }
            }
            return .scalar(YAMLScalar(scalar.string, tag: tag))
        case .mapping where tag == .map, .sequence where tag == .seq:
            return node
        default:
            throw YAMLError("mismatched explicit tag \(tag.rawValue)")
        }
    }
}

enum YAMLQuotedScalar {
    static func end(in text: String, at start: String.Index) -> String.Index? {
        guard start < text.endIndex else { return nil }
        let quote = text[start]
        guard quote == "'" || quote == "\"" else { return nil }
        var cursor = text.index(after: start)
        while cursor < text.endIndex {
            let char = text[cursor]
            if quote == "'" {
                if char == "'" {
                    let next = text.index(after: cursor)
                    if next < text.endIndex, text[next] == "'" {
                        cursor = text.index(after: next)
                    } else {
                        return next
                    }
                } else {
                    cursor = text.index(after: cursor)
                }
            } else if char == "\\" {
                let escaped = text.index(after: cursor)
                guard escaped < text.endIndex else { return nil }
                cursor = text.index(after: escaped)
            } else if char == "\"" {
                return text.index(after: cursor)
            } else {
                cursor = text.index(after: cursor)
            }
        }
        return nil
    }
}

enum YAMLFlowDepth {
    static func depth(of text: String) -> Int {
        var scanner = YAMLFlowDepthScanner(text: text)
        scanner.scan()
        return scanner.depth
    }
}

private struct YAMLFlowDepthScanner {
    enum State {
        case start
        case prefix
        case plain
        case quoted
    }

    let text: String
    var cursor: String.Index
    var depth = 0
    var state = State.start

    init(text: String) {
        self.text = text
        cursor = text.startIndex
    }

    mutating func scan() {
        while cursor < text.endIndex {
            consumeOne()
        }
    }

    private mutating func consumeOne() {
        let char = text[cursor]
        if state == .prefix {
            consumePrefix(char)
            return
        }
        if state == .start, consumeScalarStart(char) {
            return
        }
        if char == "#", isCommentStart() {
            skipComment()
            return
        }
        consumeToken(char)
    }

    private mutating func consumePrefix(_ char: Character) {
        if isSpace(char) {
            state = .start
            advance()
        } else if isDelimiter(char) {
            state = .start
        } else {
            advance()
        }
    }

    private mutating func consumeScalarStart(_ char: Character) -> Bool {
        if isSpace(char) {
            advance()
            return true
        }
        if char == "#" {
            skipComment()
            return true
        }
        if char == "'" || char == "\"" {
            consumeQuoted()
            return true
        }
        if char == "&" || char == "!" {
            state = .prefix
            advance()
            return true
        }
        return false
    }

    private mutating func consumeQuoted() {
        guard let end = YAMLQuotedScalar.end(in: text, at: cursor) else {
            cursor = text.endIndex
            return
        }
        cursor = end
        state = .quoted
    }

    private mutating func consumeToken(_ char: Character) {
        switch char {
        case "[", "{":
            depth += 1
            state = .start
        case "]", "}":
            depth -= 1
            state = .plain
        case ",":
            state = .start
        case ":":
            state = state == .quoted || colonBoundary() ? .start : .plain
        default:
            if !isSpace(char) {
                state = .plain
            }
        }
        advance()
    }

    private func isSpace(_ char: Character) -> Bool {
        char == " " || char == "\t" || char == "\n"
    }

    private func isDelimiter(_ char: Character) -> Bool {
        char == "," || char == "[" || char == "]" || char == "{" || char == "}"
    }

    private func colonBoundary() -> Bool {
        guard let char = yamlCharacter(in: text, after: cursor) else { return true }
        return isSpace(char) || char == "," || char == "}" || char == "]"
    }

    private func isCommentStart() -> Bool {
        guard cursor > text.startIndex else { return true }
        let before = text.index(before: cursor)
        return isSpace(text[before])
    }

    private mutating func skipComment() {
        while cursor < text.endIndex, text[cursor] != "\n" {
            advance()
        }
    }

    private mutating func advance() {
        cursor = text.index(after: cursor)
    }
}
