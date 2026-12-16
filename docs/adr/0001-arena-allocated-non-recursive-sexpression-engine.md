---
status: accepted
date: 2026-12-15
---

# 0001 — Arena-allocated, non-recursive S-expression parser and static checker

## Context

Recursive tree-node parsers allocate one heap object or boxed indirect enum per S-expression list and overflow the thread stack on deeply nested untrusted input (such as adversarial `((((...))))` Lisp or Sandbox Profile Language files).

## Decision

1. **Flat 12-byte tokens and 16-byte arena nodes:** `LispDocument` stores all tokens and CST/AST nodes in contiguous value arrays (`[LispToken]`, `[LispNode]`) referencing UTF-8 byte spans into the single source buffer, using `AemiText.LineIndex` (SIMD `aemi_positions_of_either`) for on-demand 1-based line/column diagnostics and `AemiKernels.ByteSet` for SIMD delimiter scanning.
2. **Explicit stack (zero recursion):** Parsing, static checking, formatting, and JSON conversion use explicit heap-bounded work stacks (`noRecursion: true`) with a formally verified `maxDepth` limit (`Contracts` `@Spec` + `AemiFormal` SMT2/Lean 4).
3. **Typed throws everywhere:** All entry points use Swift 6 typed `throws(LispError)` or accumulate structured `LispDiagnostic` records without throwing on recoverable syntax faults.

## Consequences

Parsing touches zero per-node heap allocations, cannot stack-overflow on untrusted input, keeps raw/regex string atoms (`#"..."`) exactly as written for downstream languages such as `AemiSeatbelt`, and compiles cleanly under `.strictMemorySafety()` and `noRecursion`.

### Where trivia and delimiters are kept

- **Trivia is a lexer feature, not a document feature.** `LispLexer.tokenize(_:dialect:includeTrivia: true)` returns whitespace and comment tokens with exact byte spans. `LispParser` does not use them: `LispDocument` holds the nodes and the diagnostics, and its `source` buffer is what a tool reads trivia back from. A formatter that must keep comments tokenizes with trivia itself.
- **`LispValue` does not keep `[...]` or comments.** `LispNode.Kind.bracketList` survives in a document, but `LispValue.from(_:)` turns it into `.list`, and a value tree has no trivia. Formatting a value is canonical, not lossless.

### Limits

- `LispDialect.maxInputBytes` is at most `LispDialect.largestInputBytes` (1,000,000,000), the bound `LispBounds.clampedSpanEnd` is proven for.
- `LispDialect.maxTokens` bounds tokens, and so nodes, independently of byte size: a megabyte of `()` is half a million tokens.
- A container nested deeper than `maxDepth` is reported once and skipped as a whole, up to its own closing delimiter, so the lists around it keep their delimiters.
- An integer that does not fit in `Int64` is `L005`, never a quiet zero.
