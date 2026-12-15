public import AemiText

/// Immutable UTF-8 source buffer paired with a SIMD-accelerated `AemiText.LineIndex`.
public struct LispSource: Sendable, Hashable {
    public let path: String?
    public let bytes: [UInt8]
    public let lineIndex: LineIndex

    public init(bytes: [UInt8], path: String? = nil) {
        self.path = path
        self.bytes = bytes
        self.lineIndex = LineIndex(bytes, breaks: .lineFeedOrReturn)
    }

    public init(_ text: String, path: String? = nil) {
        self.init(bytes: Array(text.utf8), path: path)
    }

    /// Slices `span` out of `bytes` without bounds overflow.
    public func slice(_ span: LispByteSpan) -> ArraySlice<UInt8> {
        let lo = Swift.min(Int(span.start), bytes.count)
        let hi = LispBounds.clampedSpanEnd(start: lo, length: span.count, totalBytes: bytes.count)
        return bytes[lo ..< hi]
    }

    /// Decodes `span` as UTF-8 text on demand.
    public func text(of span: LispByteSpan) -> String {
        String(decoding: slice(span), as: UTF8.self)
    }

    /// Resolves 1-based line and scalar column coordinates for `span`.
    public func location(of span: LispByteSpan) -> LispSourceRange {
        LispSourceRange(
            start: lineIndex.location(of: Int(span.start)),
            end: lineIndex.location(of: Int(span.end))
        )
    }
}
