internal import AemiKernels

/// SIMD-accelerated UTF-8 byte lexer for Lisp / Scheme / TinyScheme / SBPL dialects.
public struct LispLexer: Sendable {
    public struct Output: Sendable {
        public let source: LispSource
        public let tokens: [LispToken]
        public let diagnostics: [LispDiagnostic]

        public init(source: LispSource, tokens: [LispToken], diagnostics: [LispDiagnostic]) {
            self.source = source
            self.tokens = tokens
            self.diagnostics = diagnostics
        }
    }

    static let whitespaceSet = AemiKernels.ByteSet([0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x20])
    static let atomDelimiterSet = AemiKernels.ByteSet([
        0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x20,
        0x22,
        0x27,
        0x28, 0x29,
        0x2C,
        0x3B,
        0x5B, 0x5D,
        0x60
    ])

    /// Tokenizes `source` according to `dialect`, optionally retaining whitespace and comment trivia tokens.
    public static func tokenize(
        _ source: LispSource,
        dialect: LispDialect = .sbpl,
        includeTrivia: Bool = false
    ) -> Output {
        let bytes = source.bytes
        if bytes.count > dialect.maxInputBytes {
            let diag = LispDiagnostic(
                severity: .error,
                code: .inputTooLarge,
                message: "Input of \(bytes.count) bytes exceeds dialect maxInputBytes (\(dialect.maxInputBytes)).",
                span: LispByteSpan(start: 0, length: 0, totalBytes: bytes.count)
            )
            let eof = LispToken(kind: .eof, start: UInt32(Swift.min(bytes.count, Int(UInt32.max))), length: 0)
            return Output(source: source, tokens: [eof], diagnostics: [diag])
        }
        var scanner = Scanner(bytes: bytes, dialect: dialect, includeTrivia: includeTrivia)
        scanner.scanAll()
        return Output(source: source, tokens: scanner.tokens, diagnostics: scanner.diagnostics)
    }

    public static func tokenize(
        _ text: String,
        path: String? = nil,
        dialect: LispDialect = .sbpl,
        includeTrivia: Bool = false
    ) -> Output {
        tokenize(LispSource(text, path: path), dialect: dialect, includeTrivia: includeTrivia)
    }
}
