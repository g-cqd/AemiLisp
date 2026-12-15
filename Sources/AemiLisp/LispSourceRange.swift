public import AemiText

/// 1-based line, Unicode scalar column, and 0-based UTF-8 byte offset range resolved via `AemiText.LineIndex`.
public struct LispSourceRange: Sendable, Hashable, CustomStringConvertible {
    public let start: LineIndex.Location
    public let end: LineIndex.Location

    public init(start: LineIndex.Location, end: LineIndex.Location) {
        self.start = start
        self.end = end
    }

    public var description: String { "\(start.line):\(start.column)-\(end.line):\(end.column)" }
}
