// @dl:disable near-clone -- token and AST node kind tables mirror lexical vs syntactic atom categories by design
/// Packed arena node stored in `LispDocument.nodes` (zero ARC references per S-expression node).
public struct LispNode: Sendable, Hashable {
    public enum Kind: UInt8, Sendable, Hashable {
        case symbol = 1
        case integer = 2
        case float = 3
        case booleanTrue = 4
        case booleanFalse = 5
        case string = 6
        case hashString = 7
        case list = 8
        case bracketList = 9
        case vector = 10
        case dottedList = 11
        case quote = 12
        case quasiquote = 13
        case unquote = 14
        case unquoteSplicing = 15
        case character = 16
    }

    public let kind: Kind
    public let flags: LispToken.Flags
    public let spanStart: UInt32
    public let spanEnd: UInt32
    public let firstChild: LispNodeID
    public let nextSibling: LispNodeID

    public init(
        kind: Kind,
        flags: LispToken.Flags = [],
        span: LispByteSpan,
        firstChild: LispNodeID = .none,
        nextSibling: LispNodeID = .none
    ) {
        self.kind = kind
        self.flags = flags
        self.spanStart = span.start
        self.spanEnd = span.end
        self.firstChild = firstChild
        self.nextSibling = nextSibling
    }

    public var span: LispByteSpan { LispByteSpan(start: spanStart, end: spanEnd) }
}
// @dl:enable near-clone
