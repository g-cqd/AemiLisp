// @dl:disable near-clone -- token and AST node kind tables mirror lexical vs syntactic atom categories by design
/// Compact token produced by `LispLexer`.
public struct LispToken: Sendable, Hashable {
    public enum Kind: UInt8, Sendable, Hashable, CaseIterable {
        case leftParen = 1
        case rightParen = 2
        case leftBracket = 3
        case rightBracket = 4
        case vectorOpen = 5
        case dot = 6
        case quote = 7
        case quasiquote = 8
        case unquote = 9
        case unquoteSplicing = 10
        case symbol = 11
        case integer = 12
        case float = 13
        case booleanTrue = 14
        case booleanFalse = 15
        case string = 16
        case hashString = 17
        case lineComment = 18
        case blockComment = 19
        case whitespace = 20
        case unknown = 21
        case eof = 22
        /// A `#\\x` character literal such as `#\\a`, `#\\(`, `#\\space`, or `#\\x41`.
        case character = 23

        public var isTrivia: Bool {
            self == .whitespace || self == .lineComment || self == .blockComment
        }
    }

    public struct Flags: OptionSet, Sendable, Hashable {
        public let rawValue: UInt8
        public init(rawValue: UInt8) { self.rawValue = rawValue }
        /// Set on `.string` when the literal contains `\\` escape sequences requiring unescaping.
        public static let hasEscapes = Self(rawValue: 1 << 0)
        /// Set on `.integer` when written with a `#x`, `#o`, `#b`, or `#d` radix prefix.
        public static let hasRadixPrefix = Self(rawValue: 1 << 1)
    }

    public let kind: Kind
    public let flags: Flags
    public let start: UInt32
    public let length: UInt32

    public init(kind: Kind, flags: Flags = [], start: UInt32, length: UInt32) {
        self.kind = kind
        self.flags = flags
        self.start = start
        self.length = length
    }

    public var span: LispByteSpan {
        LispByteSpan(start: start, end: start &+ length)
    }
}
// @dl:enable near-clone
