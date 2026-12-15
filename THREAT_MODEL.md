# Threat Model — AemiLisp

## Inputs

| Input | Trust | Limit | Tests |
| --- | --- | --- | --- |
| UTF-8 S-expression source bytes (`LispLexer`, `LispParser`) | Untrusted | `maxInputBytes` (64 MiB), `maxDepth` (512..65,536) | `AemiLispTests` |
| Symbol & identifier strings (`LispChecker`) | Untrusted | Keyed SipHash-1-3 (`AemiInterner`), linear-time `AemiRegex` | `AemiLispTests` |
| JSON-encoded S-expressions (`LispValue.decodeJSON`) | Untrusted | `AemiJSON` decoder depth & size bounds | `AemiLispTests` |

## Trust boundaries

`AemiLisp` runs entirely in-process over caller-provided memory buffers with zero ambient filesystem, subprocess, or network authority. Every input byte slice and nesting step crosses a deterministic validation boundary backed by `Contracts` `@Spec` proofs (`clampedSpanEnd`, `depthWithinLimit`, `nextCommentDepth`).
