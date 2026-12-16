internal import AemiJSON

/// Algebraic S-expression value tree for programmatic construction, JSON interchange, and AST rewriting.
public enum LispValue: Sendable, Hashable, Codable {
    case symbol(String)
    case integer(Int64)
    case float(Double)
    case boolean(Bool)
    case string(String)
    /// Apple TinyScheme / SBPL raw or regular-expression string (`#"..."`).
    case hashString(String)
    /// A character literal (`#\\a`, `#\\space`).
    case character(UInt32)
    case list([LispValue])
    case vector([LispValue])
    case dottedList(head: [LispValue], tail: [LispValue])
    case quoted(QuoteKind, [LispValue])

    public enum QuoteKind: String, Sendable, Hashable, Codable {
        case quote
        case quasiquote
        case unquote
        case unquoteSplicing = "unquote-splicing"
    }

    /// The character literal for `scalar`.
    public static func character(scalar: Unicode.Scalar) -> LispValue { .character(scalar.value) }

    public static func call(_ head: String, @LispBuilder _ arguments: () -> [LispValue]) -> LispValue {
        .list([.symbol(head)] + arguments())
    }

    /// Non-recursively materializes root nodes of `document` into `[LispValue]`.
    public static func from(_ document: LispDocument) -> [LispValue] {
        document.roots.map { materialize($0, in: document) }
    }

    /// Non-recursively materializes a single arena node `root` from `document`.
    public static func materialize(_ root: LispNodeID, in document: LispDocument) -> LispValue {
        enum Step {
            case enter(LispNodeID)
            case assemble(LispNode.Kind, Int)
        }
        var work: [Step] = [.enter(root)]
        var built: [LispValue] = []
        while let step = work.popLast() {
            switch step {
                case .enter(let id):
                    let node = document[id]
                    switch node.kind {
                        case .symbol:
                            built.append(.symbol(document.rawText(of: id)))
                        case .integer:
                            built.append(
                                document.integerValue(of: id).map { .integer($0) } ?? .symbol(document.rawText(of: id))
                            )
                        case .float:
                            built.append(
                                document.floatValue(of: id).map { .float($0) } ?? .symbol(document.rawText(of: id))
                            )
                        case .character:
                            built.append(
                                document.characterValue(of: id).map { .character($0.value) }
                                    ?? .symbol(document.rawText(of: id))
                            )
                        case .booleanTrue:
                            built.append(.boolean(true))
                        case .booleanFalse:
                            built.append(.boolean(false))
                        case .string:
                            built.append(.string(document.stringValue(of: id) ?? ""))
                        case .hashString:
                            built.append(.hashString(document.stringValue(of: id) ?? ""))
                        case .list, .bracketList, .vector, .dottedList, .quote, .quasiquote, .unquote, .unquoteSplicing:
                            let kids = document.children(of: id)
                            work.append(.assemble(node.kind, kids.count))
                            for child in kids.reversed() {
                                work.append(.enter(child))
                            }
                    }
                case .assemble(let kind, let count):
                    let start = built.count - count
                    let items = Array(built[start ..< built.count])
                    built.removeSubrange(start ..< built.count)
                    built.append(wrapContainer(kind: kind, items: items))
            }
        }
        return built.last ?? .list([])
    }

    private static func wrapContainer(kind: LispNode.Kind, items: [LispValue]) -> LispValue {
        switch kind {
            case .vector:
                return .vector(items)
            case .dottedList where items.count >= 2:
                return .dottedList(head: Array(items.dropLast()), tail: [items[items.count - 1]])
            case .quote:
                return .quoted(.quote, items)
            case .quasiquote:
                return .quoted(.quasiquote, items)
            case .unquote:
                return .quoted(.unquote, items)
            case .unquoteSplicing:
                return .quoted(.unquoteSplicing, items)
            default:
                return .list(items)
        }
    }

    /// Encodes `values` to canonical JSON bytes via `AemiJSON`.
    public static func encodeJSON(_ values: [LispValue]) throws -> [UInt8] {
        try AemiJSON.JSONEncoder().encodeToBytes(values)
    }

    /// Decodes `[LispValue]` from JSON bytes via `AemiJSON`.
    public static func decodeJSON(_ bytes: [UInt8]) throws -> [LispValue] {
        try AemiJSON.JSONDecoder().decode([LispValue].self, from: bytes)
    }
}
