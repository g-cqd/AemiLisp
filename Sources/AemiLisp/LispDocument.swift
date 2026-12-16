/// Arena-allocated S-expression document holding all nodes contiguously alongside its `LispSource`.
public struct LispDocument: Sendable {
    public let source: LispSource
    public let nodes: [LispNode]
    public let roots: [LispNodeID]
    public let diagnostics: [LispDiagnostic]

    public init(source: LispSource, nodes: [LispNode], roots: [LispNodeID], diagnostics: [LispDiagnostic]) {
        self.source = source
        self.nodes = nodes
        self.roots = roots
        self.diagnostics = diagnostics
    }

    public var hasErrors: Bool {
        diagnostics.contains { $0.severity == .error }
    }

    public subscript(id: LispNodeID) -> LispNode {
        nodes[Int(id.rawValue)]
    }

    /// Direct children of `id` in source order (for `.dottedList`, the last child is the cdr tail after `.`).
    public func children(of id: LispNodeID) -> [LispNodeID] {
        var out: [LispNodeID] = []
        var cur = self[id].firstChild
        while cur != .none {
            out.append(cur)
            cur = self[cur].nextSibling
        }
        return out
    }

    /// Raw UTF-8 text of `id`'s source span.
    public func rawText(of id: LispNodeID) -> String {
        source.text(of: self[id].span)
    }

    /// Unescaped string payload for `.string` (`"..."`) or inner raw text for `.hashString` (`#"..."`).
    public func stringValue(of id: LispNodeID) -> String? {
        let node = self[id]
        let slice = source.slice(node.span)
        switch node.kind {
            case .string:
                guard slice.count >= 2, slice.first == 0x22, slice.last == 0x22 else { return nil }
                let body = slice.dropFirst().dropLast()
                guard node.flags.contains(.hasEscapes) else {
                    return String(decoding: body, as: UTF8.self)
                }
                return Self.unescapeString(body)
            case .hashString:
                guard slice.count >= 3, slice.last == 0x22 else { return nil }
                return String(decoding: slice.dropFirst(2).dropLast(), as: UTF8.self)
            default:
                return nil
        }
    }

    /// Parses `.integer` nodes across decimal, `0x...`, and Scheme `#x`/`#o`/`#b`/`#d` radices, or nil for a value outside `Int64`
    /// (the lexer reports those, so a parsed document holds none).
    public func integerValue(of id: LispNodeID) -> Int64? {
        guard self[id].kind == .integer else { return nil }
        return LispNumbers.int64(source.slice(self[id].span))
    }

    /// The scalar of a `.character` node (`#\\a`, `#\\space`, `#\\x41`).
    public func characterValue(of id: LispNodeID) -> Unicode.Scalar? {
        guard self[id].kind == .character else { return nil }
        let slice = source.slice(self[id].span)
        guard slice.count >= 3 else { return nil }
        return LispNumbers.character(slice.dropFirst(2))
    }

    /// Parses `.float` (or `.integer`) nodes without calling C `strtod`.
    public func floatValue(of id: LispNodeID) -> Double? {
        let node = self[id]
        if node.kind == .integer, let i = integerValue(of: id) { return Double(i) }
        guard node.kind == .float else { return nil }
        if let special = LispNumbers.specialFloat(source.slice(node.span)) { return special }
        return Double(rawText(of: id))
    }

    private static func unescapeString(_ body: ArraySlice<UInt8>) -> String {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(body.count)
        var i = body.startIndex
        while i < body.endIndex {
            let b = body[i]
            guard b == 0x5C, i + 1 < body.endIndex else {
                bytes.append(b)
                i += 1
                continue
            }
            let esc = body[i + 1]
            i += 2
            switch esc {
                case 0x6E: bytes.append(0x0A)
                case 0x72: bytes.append(0x0D)
                case 0x74: bytes.append(0x09)
                case 0x30: bytes.append(0x00)
                case 0x61: bytes.append(0x07)
                case 0x62: bytes.append(0x08)
                case 0x66: bytes.append(0x0C)
                case 0x76: bytes.append(0x0B)
                case 0x78 where i + 1 < body.endIndex:
                    if let hi = hexVal(body[i]), let lo = hexVal(body[i + 1]) {
                        appendScalar(UInt32(hi << 4 | lo), to: &bytes)
                        i += 2
                    }
                default:
                    bytes.append(esc)
            }
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    /// `\xHH` names the code point U+00HH, so it is written out as UTF-8: a lone byte above 0x7F is not valid text.
    private static func appendScalar(_ value: UInt32, to bytes: inout [UInt8]) {
        if value < 0x80 {
            bytes.append(UInt8(value))
        } else {
            bytes.append(UInt8(0xC0 | (value >> 6)))
            bytes.append(UInt8(0x80 | (value & 0x3F)))
        }
    }

    private static func hexVal(_ b: UInt8) -> UInt8? {
        if b >= 0x30, b <= 0x39 { return b - 0x30 }
        if b >= 0x61, b <= 0x66 { return b - 0x61 + 10 }
        if b >= 0x41, b <= 0x46 { return b - 0x41 + 10 }
        return nil
    }
}
