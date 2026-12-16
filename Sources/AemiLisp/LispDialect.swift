/// Configures lexical and syntactic capabilities for a Lisp / Scheme / S-expression dialect.
public struct LispDialect: Sendable, Hashable {
    /// Allows nested `#| ... |#` block comments.
    public var allowsBlockComments: Bool
    /// Allows `#"..."#` raw / regular-expression literals (used by Apple TinyScheme / SBPL).
    public var allowsHashStringLiterals: Bool
    /// Allows Scheme radix prefixes (`#x`, `#o`, `#b`, `#d`).
    public var allowsRadixNumbers: Bool
    /// Allows floating-point number literals (`3.14`, `1e-5`).
    public var allowsFloats: Bool
    /// Allows vector literals `#(...)`.
    public var allowsVectors: Bool
    /// Allows `[...]` as list delimiters alongside `(...)`.
    public var allowsSquareBracketLists: Bool
    /// Allows dotted pairs `(a . b)`.
    public var allowsDottedPairs: Bool
    /// Allows quote/quasiquote/unquote/unquote-splicing (`'`, `\``, `,`, `,@`).
    public var allowsQuoteShorthands: Bool
    /// Allows `#\\a`, `#\\space`, and `#\\x41` character literals.
    public var allowsCharacterLiterals: Bool
    /// Maximum list/macro nesting depth before `LispDiagnostic.Code.nestingLimitExceeded` stops expansion (stack-free DoS cap).
    public var maxDepth: Int
    /// Maximum UTF-8 input size in bytes (defaults to 64 MiB, at most `LispDialect.largestInputBytes`).
    public var maxInputBytes: Int
    /// Maximum tokens, trivia included, before scanning stops with `LispDiagnostic.Code.inputTooLarge`. Nodes never outnumber tokens, so
    /// this also bounds the arena.
    public var maxTokens: Int

    /// The largest `maxInputBytes` allowed: the bound `LispBounds.clampedSpanEnd` is proven for.
    public static let largestInputBytes = 1_000_000_000

    public init(
        allowsBlockComments: Bool = true,
        allowsHashStringLiterals: Bool = true,
        allowsRadixNumbers: Bool = true,
        allowsFloats: Bool = true,
        allowsVectors: Bool = true,
        allowsSquareBracketLists: Bool = true,
        allowsDottedPairs: Bool = true,
        allowsQuoteShorthands: Bool = true,
        allowsCharacterLiterals: Bool = true,
        maxDepth: Int = 512,
        maxInputBytes: Int = 64 * 1024 * 1024,
        maxTokens: Int = 16 * 1024 * 1024
    ) {
        self.allowsBlockComments = allowsBlockComments
        self.allowsHashStringLiterals = allowsHashStringLiterals
        self.allowsRadixNumbers = allowsRadixNumbers
        self.allowsFloats = allowsFloats
        self.allowsVectors = allowsVectors
        self.allowsSquareBracketLists = allowsSquareBracketLists
        self.allowsDottedPairs = allowsDottedPairs
        self.allowsQuoteShorthands = allowsQuoteShorthands
        self.allowsCharacterLiterals = allowsCharacterLiterals
        self.maxDepth = Swift.max(1, Swift.min(maxDepth, 65_536))
        self.maxInputBytes = Swift.max(64, Swift.min(maxInputBytes, Self.largestInputBytes))
        self.maxTokens = Swift.max(16, Swift.min(maxTokens, Int(UInt32.max)))
    }

    /// Standard R5RS / R7RS Scheme dialect.
    public static let scheme = Self(allowsHashStringLiterals: false)

    /// Apple TinyScheme / Sandbox Profile Language (SBPL v1–v3) dialect, with `#"regex"#` literals and `#| ... |#`.
    public static let sbpl = Self(allowsHashStringLiterals: true, allowsSquareBracketLists: false)

    /// Minimal strict S-expression configuration (Canonical S-expressions / data interchange).
    public static let minimal = Self(
        allowsBlockComments: false,
        allowsHashStringLiterals: false,
        allowsRadixNumbers: false,
        allowsVectors: false,
        allowsSquareBracketLists: false,
        allowsDottedPairs: false,
        allowsQuoteShorthands: false,
        allowsCharacterLiterals: false
    )
}
