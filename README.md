# AemiLisp

High-performance, non-recursive, arena-allocated Lisp / Scheme / S-expression lexer, parser, static checker, and canonical formatter for Swift 6.4.

- **Zero per-node heap allocations:** 12-byte tokens and 16-byte flat arena nodes over UTF-8 byte slices, accelerated by `AemiKernels.ByteSet` SIMD scans and `AemiText.LineIndex`.
- **Stack-safe & formally verified:** zero recursion (`noRecursion` enforced), bounded nesting depth, and `Contracts` `@Spec` + `AemiFormal` SMT2/Lean 4 proofs.
- **Rich dialect configuration:** Scheme / R5RS, Apple TinyScheme / SBPL (`#"regex"#` literals, `#| ... |#` nested block comments, `#x`/`#o`/`#b` radices), quote/quasiquote/unquote/splice reader macros, vectors `#(...)`, and dotted pairs.
