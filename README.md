# AemiLisp

High-performance, non-recursive, arena-allocated Lisp / Scheme / S-expression lexer, parser, static checker, and canonical formatter for Swift 6.4.

- **Zero per-node heap allocations:** 12-byte tokens and 16-byte flat arena nodes over UTF-8 byte slices, accelerated by `AemiKernels.ByteSet` SIMD scans and `AemiText.LineIndex`.
- **Stack-safe & formally verified:** zero recursion (`noRecursion` enforced), bounded nesting depth, and `Contracts` `@Spec` + `AemiFormal` SMT2/Lean 4 proofs.
- **Rich dialect configuration:** Scheme / R5RS, Apple TinyScheme / SBPL (`#"regex"#` literals, `#| ... |#` nested block comments, `#x`/`#o`/`#b` radices), quote/quasiquote/unquote/splice reader macros, vectors `#(...)`, and dotted pairs.

## What it reads

AemiLisp reads the **Apple TinyScheme / SBPL v1–v3** family first, and a **core of R5RS/R7RS Scheme**. It is not a reader for every Lisp.

| Family | Status | Notes |
| --- | --- | --- |
| Apple TinyScheme / SBPL v1–v3 | Supported | Parses `/System/Library/Sandbox/Profiles/system.sb`; `#"..."` literals read and format back exactly as written. |
| R5RS / R7RS core | Partial | Lists, `[...]`, vectors, dotted pairs, quote forms, `#\` characters, `#x`/`#o`/`#b`/`#d`, `+inf.0`/`-inf.0`/`+nan.0`. **Not read:** `#;` datum comments, `\|symbol\|`, rationals and complex numbers, `#e`/`#i`, `#u8(...)`, datum labels. |
| Common Lisp, Clojure/EDN, Emacs Lisp | Not supported | `,` is unquote, not whitespace; no `{}` maps, `#{}` sets, `:keyword`, `#'`, or `?a`. |
| Strict S-expression data | Partly | `LispDialect.minimal` turns off comments of `#|` form, radix numbers, vectors, brackets, dots, quote forms, and `#\`. `;` comments and `"` strings stay on. |

Literals that do not fit are errors, not guesses: an integer beyond `Int64` is `L005`, and `maxDepth`, `maxInputBytes`, and `maxTokens` bound what one document can cost.

`LispChecker` checks `define`, `lambda`, `let`, named `let`, `let*`, `letrec`/`letrec*`, and quasiquote (only what is unquoted is looked up). Those binding forms are built in; the schema adds arity rules and builtins, not new binding forms.
