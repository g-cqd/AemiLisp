/// Half-open UTF-8 byte span `[start, end)` inside a `LispSource`.
public struct LispByteSpan: Sendable, Hashable, Codable {
    public let start: UInt32
    public let end: UInt32

    public init(start: UInt32, end: UInt32) {
        self.start = start
        self.end = end >= start ? end : start
    }

    public init(start: Int, length: Int, totalBytes: Int) {
        let clampedStart = Swift.max(0, Swift.min(start, totalBytes))
        let clampedEnd = LispBounds.clampedSpanEnd(
            start: clampedStart,
            length: Swift.max(0, length),
            totalBytes: totalBytes
        )
        self.start = UInt32(clampedStart)
        self.end = UInt32(clampedEnd)
    }

    public var count: Int { Int(end - start) }
    public var range: Range<Int> { Int(start) ..< Int(end) }
}
