# Security Policy

## Scope

`AemiLisp` parses and validates untrusted S-expression inputs using an explicit bounded stack (zero recursion, immune to stack-overflow DoS) and `Contracts`-verified byte-slice bounds. No network or filesystem I/O is performed unless explicitly requested by caller bytes.

## Reporting a Vulnerability

Report security issues privately via [GitHub Security Advisories](https://github.com/g-cqd/AemiLisp/security/advisories/new).
