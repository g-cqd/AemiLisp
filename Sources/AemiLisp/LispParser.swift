/// Non-recursive, explicit-stack S-expression parser targeting `LispDocument`'s flat node arena.
public enum LispParser {
    enum FrameKind {
        case list(close: LispToken.Kind, nodeKind: LispNode.Kind)
        case prefixMacro(nodeKind: LispNode.Kind)
    }

    struct OpenFrame {
        let kind: FrameKind
        let startOffset: UInt32
        var children: [LispNodeID] = []
        var sawDot = false
        var dotSpan: LispByteSpan?
        var afterDotCount = 0
    }

    /// Parses `source` under `dialect`, recovering from mismatched delimiters and accumulating structured diagnostics.
    public static func parse(_ source: LispSource, dialect: LispDialect = .sbpl) -> LispDocument {
        let lexed = LispLexer.tokenize(source, dialect: dialect, includeTrivia: false)
        var builder = Builder(
            source: source,
            tokens: lexed.tokens,
            diagnostics: lexed.diagnostics,
            maxDepth: dialect.maxDepth
        )
        return builder.build()
    }

    public static func parse(_ text: String, path: String? = nil, dialect: LispDialect = .sbpl) -> LispDocument {
        parse(LispSource(text, path: path), dialect: dialect)
    }

    /// Strictly parses `text` and throws a typed `LispError` if any lexer or parser error diagnostic occurs.
    public static func parseStrict(
        _ text: String,
        path: String? = nil,
        dialect: LispDialect = .sbpl
    ) throws(LispError) -> LispDocument {
        let doc = parse(text, path: path, dialect: dialect)
        let errors = doc.diagnostics.filter { $0.severity == .error }
        if !errors.isEmpty { throw LispError(errors) }
        return doc
    }
}
