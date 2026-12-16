/// Non-recursive canonical compact and indented pretty serializer for `LispValue` and `LispDocument`.
public enum LispFormatter {
    public struct Style: Sendable, Hashable {
        public var indentSpaces: Int
        public var maxInlineLength: Int
        public var separateTopLevelWithBlankLine: Bool

        public init(
            indentSpaces: Int = 2,
            maxInlineLength: Int = 80,
            separateTopLevelWithBlankLine: Bool = false
        ) {
            self.indentSpaces = Swift.max(0, indentSpaces)
            self.maxInlineLength = Swift.max(0, maxInlineLength)
            self.separateTopLevelWithBlankLine = separateTopLevelWithBlankLine
        }

        /// Single-line minimal whitespace representation (ideal for `sandbox-exec -p` arguments).
        public static let compact = Self(indentSpaces: 0, maxInlineLength: Int.max)

        /// Readable indented multi-line Lisp / SBPL formatting.
        public static let pretty = Self(indentSpaces: 2, maxInlineLength: 76, separateTopLevelWithBlankLine: true)
    }

    private struct ListFrame {
        let prefix: String
        let suffix: String
        let count: Int
        let depth: Int
        let dotted: Bool
    }

    private enum WorkItem {
        case emit(LispValue, depth: Int)
        case joinList(ListFrame)
    }

    public static func formatDocument(_ document: LispDocument, style: Style = .pretty) -> String {
        formatAll(LispValue.from(document), style: style)
    }

    public static func formatAll(_ values: [LispValue], style: Style = .pretty) -> String {
        let separator =
            style.indentSpaces == 0
            ? " "
            : (style.separateTopLevelWithBlankLine ? "\n\n" : "\n")
        return values.map { format($0, style: style) }.joined(separator: separator)
    }

    /// Non-recursively formats a single `LispValue` using an explicit work stack.
    public static func format(_ root: LispValue, style: Style = .pretty) -> String {
        var tasks: [WorkItem] = [.emit(root, depth: 0)]
        var parts: [String] = []
        while let task = tasks.popLast() {
            switch task {
                case .emit(let value, let depth):
                    enqueueValue(value, depth: depth, into: &tasks, parts: &parts)
                case .joinList(let frame):
                    let start = parts.count - frame.count
                    let rendered = Array(parts[start ..< parts.count])
                    parts.removeSubrange(start ..< parts.count)
                    parts.append(assembleList(rendered, frame: frame, style: style))
            }
        }
        return parts.last ?? ""
    }

    private static func enqueueValue(
        _ value: LispValue,
        depth: Int,
        into tasks: inout [WorkItem],
        parts: inout [String]
    ) {
        switch value {
            case .symbol(let sym):
                parts.append(sym)
            case .integer(let n):
                parts.append(String(n))
            case .float(let d):
                parts.append(floatLiteral(d))
            case .character(let value):
                parts.append(Unicode.Scalar(value).map(characterLiteral) ?? "#\\xFFFD")
            case .boolean(let b):
                parts.append(b ? "#t" : "#f")
            case .string(let s):
                parts.append(escapeQuotedString(s, hashPrefix: false))
            case .hashString(let s):
                parts.append(escapeQuotedString(s, hashPrefix: true))
            case .list(let items):
                enqueueChildren(
                    items,
                    frame: ListFrame(prefix: "(", suffix: ")", count: items.count, depth: depth, dotted: false),
                    into: &tasks
                )
            case .vector(let items):
                enqueueChildren(
                    items,
                    frame: ListFrame(prefix: "#(", suffix: ")", count: items.count, depth: depth, dotted: false),
                    into: &tasks
                )
            case .dottedList(let head, let tail):
                // One tail element is the cdr. Any other count is the elements of a proper list, which has no dot.
                let all = head + tail
                enqueueChildren(
                    all,
                    frame: ListFrame(
                        prefix: "(",
                        suffix: ")",
                        count: all.count,
                        depth: depth,
                        dotted: tail.count == 1
                    ),
                    into: &tasks
                )
            case .quoted(let kind, let items):
                enqueueChildren(
                    items,
                    frame: ListFrame(
                        prefix: quotePrefix(for: kind),
                        suffix: "",
                        count: items.count,
                        depth: depth,
                        dotted: false
                    ),
                    into: &tasks
                )
        }
    }

    private static func enqueueChildren(
        _ items: [LispValue],
        frame: ListFrame,
        into tasks: inout [WorkItem]
    ) {
        tasks.append(.joinList(frame))
        for item in items.reversed() {
            tasks.append(.emit(item, depth: frame.depth + 1))
        }
    }

    private static func assembleList(_ rendered: [String], frame: ListFrame, style: Style) -> String {
        guard !rendered.isEmpty else { return frame.prefix + frame.suffix }
        if frame.suffix.isEmpty { return frame.prefix + rendered.joined(separator: " ") }
        var pieces = rendered
        if frame.dotted, pieces.count >= 2 {
            let last = pieces.removeLast()
            pieces.append(".")
            pieces.append(last)
        }
        let inline = frame.prefix + pieces.joined(separator: " ") + frame.suffix
        if style.indentSpaces == 0 || (!inline.contains("\n") && inline.utf8.count <= style.maxInlineLength) {
            return inline
        }
        let pad = String(repeating: " ", count: (frame.depth + 1) * style.indentSpaces)
        let rest = pieces.dropFirst().map { pad + $0 }.joined(separator: "\n")
        return frame.prefix + pieces[0] + "\n" + rest + frame.suffix
    }

    private static func quotePrefix(for kind: LispValue.QuoteKind) -> String {
        switch kind {
            case .quote: "'"
            case .quasiquote: "`"
            case .unquote: ","
            case .unquoteSplicing: ",@"
        }
    }

    /// Escapes a string literal so arbitrary bytes can never break out of quotes.
    public static func escapeQuotedString(_ value: String, hashPrefix: Bool = false) -> String {
        if hashPrefix { return escapeHashString(value) }
        var out = "\""
        out.reserveCapacity(value.utf8.count + 4)
        for scalar in value.unicodeScalars {
            switch scalar {
                case "\"": out.append("\\\"")
                case "\\": out.append("\\\\")
                case "\n": out.append("\\n")
                case "\r": out.append("\\r")
                case "\t": out.append("\\t")
                case "\0": out.append("\\0")
                default: out.unicodeScalars.append(scalar)
            }
        }
        out.append("\"")
        return out
    }
}
