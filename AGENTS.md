# AGENTS.md — AemiLisp

- Swift 6.4 strict concurrency + `.strictMemorySafety()`, typed throws, **zero recursion** (`hygiene.noRecursion = true`), zero force-unwraps, files `<= 250` lines.
- Use `AemiKernels`, `AemiText.LineIndex`, `AemiInterner`, `AemiJSON`, `AemiRegex`, and `Contracts` (`@Spec` + `@Proof`). Never use `Foundation.JSONEncoder` / `JSONDecoder`.
- Run `.ci/swift-ci run quality`, `fcheck verify`, and `swift test` before committing.
