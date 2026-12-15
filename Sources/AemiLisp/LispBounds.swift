// @dl:disable near-clone -- pure @Spec formal contract kernels share macro attribute syntax by design
internal import Contracts

/// Formally verified bounds, nesting-depth, and block-comment invariants for `AemiLisp`.
public enum LispBounds {
    /// Proves that clamping `[start, start + length)` against `totalBytes` yields a valid non-negative subrange.
    @Proof(.realizes, .smt2("clampedSpanEnd"))
    @Spec(
        requires: [
            "totalBytes >= 0", "totalBytes <= 1_000_000_000",
            "start >= 0", "start <= totalBytes",
            "length >= 0", "length <= 1_000_000_000"
        ],
        ensures: [
            "result >= start",
            "result <= totalBytes"
        ]
    )
    public static func clampedSpanEnd(start: Int, length: Int, totalBytes: Int) -> Int {
        let remaining = totalBytes - start
        let safeLength = length <= remaining ? length : remaining
        return start + safeLength
    }

    /// Proves that parenthesis / reader-macro nesting depth never exceeds `maxDepth` (`1` = admitted, `0` = refused).
    @Proof(.realizes, .smt2("depthWithinLimit"))
    @Spec(
        requires: [
            "currentDepth >= 0",
            "maxDepth >= 1", "maxDepth <= 65_536"
        ],
        ensures: [
            "result >= 0",
            "result <= 1",
            "implies(currentDepth >= maxDepth, result == 0)",
            "implies(result == 1, currentDepth + 1 <= maxDepth)"
        ]
    )
    public static func depthWithinLimit(currentDepth: Int, maxDepth: Int) -> Int {
        currentDepth < maxDepth ? 1 : 0
    }

    /// Updates nested `#| ... |#` block-comment depth (`delta` in `{-1, 0, 1}`), never underflowing below `0`.
    @Proof(.realizes, .smt2("nextCommentDepth"))
    @Spec(
        requires: [
            "depth >= 0", "depth <= 65_536",
            "delta >= -1", "delta <= 1"
        ],
        ensures: [
            "result >= 0",
            "result <= depth + 1",
            "implies(depth == 1 && delta == -1, result == 0)"
        ]
    )
    public static func nextCommentDepth(depth: Int, delta: Int) -> Int {
        let candidate = depth + delta
        return candidate > 0 ? candidate : 0
    }
}
// @dl:enable near-clone
