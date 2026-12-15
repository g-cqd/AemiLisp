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

Parsing touches zero per-node heap allocations, cannot stack-overflow on untrusted input, preserves lossless trivia and raw/regex string atoms (`#"..."#`) for downstream languages such as `AemiSeatbelt`, and compiles cleanly under `.strictMemorySafety()` and `noRecursion`.
