internal import AemiJSON
internal import AemiRegex
internal import Foundation
internal import Testing

@testable import AemiLisp

@Suite("AemiLisp SIMD lexer, non-recursive arena parser, static checker, and canonical formatter")
struct AemiLispTests {
    @Test func `lexes and parses Scheme and Apple TinyScheme SBPL atoms, comments, radices, quotes, and dotted pairs`()
        throws
    {
        let src = #"""
            ;; Top-level comment
            #| outer #| nested block |# comment |#
            (version 3)
            (define mask #x1f)
            (define bits #b1010)
            (define flag #t)
            (allow file-read*
              (regex #"^/usr/share/.*" #"/\.CFUserTextEncoding$")
              (literal "hello\n\x41\"world\""))
            (define pair '(a . (1 2 #f)))
            (define vec #(10 -20 3.5))
            """#
        let doc = try LispParser.parseStrict(src, dialect: .sbpl)
        #expect(!doc.hasErrors)
        #expect(doc.roots.count == 7)

        let values = LispValue.from(doc)
        #expect(values[0] == .list([.symbol("version"), .integer(3)]))
        #expect(values[1] == .list([.symbol("define"), .symbol("mask"), .integer(31)]))
        #expect(values[2] == .list([.symbol("define"), .symbol("bits"), .integer(10)]))
        #expect(values[3] == .list([.symbol("define"), .symbol("flag"), .boolean(true)]))

        if case .list(let allowItems) = values[4] {
            #expect(allowItems.count == 4)
            #expect(
                allowItems[2]
                    == .list([
                        .symbol("regex"),
                        .hashString(#"^/usr/share/.*"#),
                        .hashString(#"/\.CFUserTextEncoding$"#)
                    ])
            )
            #expect(allowItems[3] == .list([.symbol("literal"), .string("hello\nA\"world\"")]))
        } else {
            Issue.record("expected allow list")
        }

        // Lossless JSON round-trip via AemiJSON
        let jsonBytes = try LispValue.encodeJSON(values)
        let decoded = try LispValue.decodeJSON(jsonBytes)
        #expect(decoded == values)

        // Compact & Pretty formatting round-trip
        let compact = LispFormatter.formatAll(values, style: .compact)
        let reparsed = try LispParser.parseStrict(compact, dialect: .sbpl)
        #expect(LispValue.from(reparsed) == values)
    }

    @Test
    func
        `recovers and reports exact diagnostics on unterminated strings, block comments, and deep nesting without stack overflow`()
    {
        let bad = "(a \"unterminated"
        let doc1 = LispParser.parse(bad, path: "bad.lisp")
        #expect(doc1.diagnostics.contains { $0.code == .unterminatedString })
        #expect(doc1.diagnostics.contains { $0.code == .expectedCloseDelimiter })
        #expect(doc1.diagnostics.first?.format(in: doc1.source).contains("bad.lisp:1:") == true)

        let badComment = "#| outer #| inner |#"
        let doc2 = LispParser.parse(badComment)
        #expect(doc2.diagnostics.contains { $0.code == .unterminatedBlockComment })

        // Adversarial 2,000-deep parentheses cannot overflow stack (explicit stack + maxDepth guard)
        let deep = String(repeating: "(", count: 2_000) + "x" + String(repeating: ")", count: 2_000)
        let restricted = LispDialect(maxDepth: 64)
        let doc3 = LispParser.parse(deep, dialect: restricted)
        #expect(doc3.diagnostics.contains { $0.code == .nestingLimitExceeded })
    }

    @Test
    func
        `static checker validates lexical let/lambda/define scopes, arity, unused bindings, and AemiRegex identifier rules`()
        throws
    {
        let code = """
            (define (helper x) (+ x 1))
            (define (caller a)
              (let ((unusedLocal (helper a))
                    (dup 1)
                    (dup 2))
                (if (= a 0)
                    (unknownFn a)
                    (not a 99))))
            """
        let doc = LispParser.parse(code, dialect: .scheme)
        var schema = LispChecker.Schema.schemeCore
        schema.identifierPattern = try Pattern("^[A-Za-z_+\\-*/=<>?!][A-Za-z0-9_+\\-*/=<>?!-]*$")
        let diags = LispChecker.check(doc, schema: schema)

        #expect(diags.contains { $0.code == .unusedBinding && $0.message.contains("unusedLocal") })
        #expect(diags.contains { $0.code == .duplicateDefinition && $0.message.contains("dup") })
        #expect(diags.contains { $0.code == .undefinedSymbol && $0.message.contains("unknownFn") })
        #expect(diags.contains { $0.code == .arityMismatch && $0.message.contains("'not'") })
    }

    @Test func `parses real macOS /System/Library/Sandbox/Profiles/system.sb cleanly without errors`() throws {
        #if os(macOS)
            let systemSB = try String(contentsOfFile: "/System/Library/Sandbox/Profiles/system.sb", encoding: .utf8)
            let doc = try LispParser.parseStrict(systemSB, path: "system.sb", dialect: .sbpl)
            #expect(!doc.roots.isEmpty)
            #expect(!doc.hasErrors)
        #endif
    }
}
