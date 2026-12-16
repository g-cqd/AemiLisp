internal import Foundation
internal import Testing

@testable import AemiLisp

/// Regressions for the 2026-12-16 compatibility audit: each test fails on the code the audit described.
@Suite("Audit regressions: literals, round trips, nesting, and checker forms")
struct AuditRegressionTests {
    private static func codes(_ text: String, dialect: LispDialect = .sbpl) -> [LispDiagnostic.Code] {
        LispParser.parse(text, dialect: dialect).diagnostics.map(\.code)
    }

    private static func values(_ text: String, dialect: LispDialect = .sbpl) -> [LispValue] {
        LispValue.from(LispParser.parse(text, dialect: dialect))
    }

    private static func check(_ text: String) -> [LispDiagnostic.Code] {
        LispChecker.check(LispParser.parse(text, dialect: .scheme)).map(\.code)
    }

    // MARK: Integers

    @Test func `a plus-signed hex integer reads as its value`() {
        #expect(Self.values("+0x10") == [.integer(16)])
        #expect(Self.values("-0x10") == [.integer(-16)])
        #expect(Self.values("#x+ff") == [.integer(255)])
    }

    @Test func `an integer outside Int64 is a diagnostic, never a silent zero`() {
        #expect(Self.codes("99999999999999999999999") == [.invalidNumberLiteral])
        #expect(Self.codes("#xFFFFFFFFFFFFFFFFF") == [.invalidNumberLiteral])
        #expect(Self.values("9223372036854775807") == [.integer(Int64.max)])
        #expect(Self.values("-9223372036854775808") == [.integer(Int64.min)])
        #expect(Self.codes("9223372036854775808") == [.invalidNumberLiteral])
    }

    @Test func `C-style hex needs radix numbers, which the minimal dialect lacks`() {
        #expect(Self.codes("0x1f", dialect: .minimal) == [.invalidNumberLiteral])
        #expect(Self.values("0x1f") == [.integer(31)])
    }

    // MARK: Strings

    @Test func `a hash string with an escaped quote formats back to what was read`() {
        let source = #"#"a\"b""#
        let first = Self.values(source)
        #expect(first == [.hashString(#"a\"b"#)])
        let text = LispFormatter.formatAll(first, style: .compact)
        #expect(text == source)
        #expect(Self.values(text) == first)
    }

    @Test func `a hash string never ends on a lone backslash or an unescaped quote`() {
        for raw in [#"trailing\"#, #"quote"inside"#, #"\\"#, ""] {
            let text = LispFormatter.formatAll([.hashString(raw)], style: .compact)
            let again = LispParser.parse(text)
            #expect(again.diagnostics.isEmpty, "\(raw) -> \(text)")
            #expect(again.roots.count == 1)
        }
    }

    @Test func `a hex escape is a code point, not a raw byte`() {
        #expect(Self.values(#""\xE9\xFF\x41""#) == [.string("\u{E9}\u{FF}A")])
    }

    // MARK: Characters

    @Test func `character literals read as one scalar, delimiters included`() {
        #expect(Self.values(#"#\a"#) == [.character(scalar: "a")])
        #expect(Self.values(#"#\space"#) == [.character(scalar: " ")])
        #expect(Self.values(#"#\x41"#) == [.character(scalar: "A")])
        #expect(Self.values(#"#\x"#) == [.character(scalar: "x")])
        #expect(Self.values(#"#\é"#) == [.character(scalar: "\u{E9}")])
    }

    @Test func `a delimiter after the backslash is the character, and the list around it stays whole`() {
        #expect(Self.values(#"(#\( x)"#) == [.list([.character(scalar: "("), .symbol("x")])])
        #expect(Self.values(#"(#\) x)"#) == [.list([.character(scalar: ")"), .symbol("x")])])
        #expect(Self.values(#"(#\; x)"#) == [.list([.character(scalar: ";"), .symbol("x")])])
        #expect(Self.values("(#\\  x)") == [.list([.character(scalar: " "), .symbol("x")])])
        #expect(Self.codes(#"(#\( #\) #\")"#).isEmpty)
    }

    @Test func `an unknown character name is reported, and every character formats back`() {
        #expect(Self.codes(#"#\nonsense"#) == [.unknownCharacter])
        let chars: [LispValue] = [
            .character(scalar: "("), .character(scalar: " "), .character(scalar: "\n"), .character(scalar: "\u{7}"),
            .character(scalar: "a")
        ]
        let text = LispFormatter.formatAll(chars, style: .compact)
        #expect(Self.values(text) == chars)
    }

    // MARK: Floats and dotted lists

    @Test func `non-finite floats format as R7RS and read back`() {
        #expect(Self.values("+inf.0 -inf.0") == [.float(.infinity), .float(-.infinity)])
        let text = LispFormatter.formatAll([.float(.infinity), .float(-.infinity), .float(.nan)], style: .compact)
        #expect(text == "+inf.0 -inf.0 +nan.0")
        let back = Self.values(text)
        #expect(back.count == 3)
        if case .float(let nan) = back[2] { #expect(nan.isNaN) } else { Issue.record("expected a float") }
    }

    @Test func `a dotted list formats with a dot only for a single tail element`() {
        let one = LispValue.dottedList(head: [.symbol("a")], tail: [.symbol("b")])
        let many = LispValue.dottedList(head: [.symbol("a")], tail: [.symbol("b"), .symbol("c")])
        #expect(LispFormatter.format(one, style: .compact) == "(a . b)")
        #expect(LispFormatter.format(many, style: .compact) == "(a b c)")
    }

    // MARK: Nesting and bounds

    @Test func `a container past maxDepth is skipped whole and the enclosing lists stay balanced`() {
        let dialect = LispDialect(maxDepth: 2)
        #expect(Self.codes("(((a)))", dialect: dialect) == [.nestingLimitExceeded])
        #expect(Self.codes("((x (a (b) c) y) z)", dialect: dialect) == [.nestingLimitExceeded])
        let doc = LispParser.parse("(p (q (r (s))) t) u", dialect: dialect)
        #expect(doc.roots.count == 2)
        #expect(LispValue.from(doc)[1] == .symbol("u"))
    }

    @Test func `a quote before a refused container quotes nothing`() {
        let doc = LispParser.parse("(a '(((b))) c)", dialect: LispDialect(maxDepth: 2))
        #expect(doc.diagnostics.map(\.code) == [.nestingLimitExceeded])
        #expect(LispValue.from(doc) == [.list([.symbol("a"), .symbol("c")])])
    }

    @Test func `maxInputBytes stays within what the bounds proof covers and maxTokens caps the arena`() {
        #expect(LispDialect(maxInputBytes: Int.max).maxInputBytes == LispDialect.largestInputBytes)
        let capped = LispDialect(maxTokens: 16)
        #expect(Self.codes(String(repeating: "() ", count: 40), dialect: capped).contains(.inputTooLarge))
    }

    // MARK: Checker

    @Test func `quasiquoted data is not looked up, only what is unquoted`() {
        #expect(Self.check("(define baz 1) `(foo bar ,baz)").isEmpty)
        #expect(Self.check("`(foo ,missing)") == [.undefinedSymbol])
        #expect(Self.check("(define y 1) `(a `(b ,(c ,y)))").isEmpty)
    }

    @Test func `define with rest parameters and the let family are checked as Scheme defines them`() {
        #expect(Self.check("(define (f a . rest) (list a rest))").isEmpty)
        #expect(Self.check("(define (g . args) args)").isEmpty)
        #expect(Self.check("(let loop ((x 0)) (if (< x 3) (loop (+ x 1)) x))").isEmpty)
        #expect(Self.check("(let* ((a 1) (b (+ a 1))) (list a b))").isEmpty)
        #expect(Self.check("(let* ((a 1) (a (+ a 1))) a)").isEmpty)
        #expect(Self.check("(letrec ((f (lambda (n) (f n)))) (f 1))").isEmpty)
    }

    @Test func `the let family still reports an unbound name and a malformed binding`() {
        #expect(Self.check("(let* ((a b)) a)") == [.undefinedSymbol])
        #expect(Self.check("(let* ((a 1) (b a)) (list a b c))") == [.undefinedSymbol])
        #expect(Self.check("(letrec ((f)) f)").contains(.malformedSpecialForm))
        #expect(Self.check("(let loop) ").contains(.malformedSpecialForm))
    }
}
