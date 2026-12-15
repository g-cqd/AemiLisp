internal import AemiInterner
public import AemiRegex

/// Configurable non-recursive static checker for Lisp / Scheme / DSL S-expressions.
///
/// Validates:
/// - Special-form & callable arity bounds (`FormRule`)
/// - Lexical scopes for `define`, `let`, and `lambda` (detecting duplicate definitions `S003`, undefined symbols `S001`, and unused local bindings `W001`)
/// - Optional linear-time `AemiRegex.Pattern` identifier syntax policy (`S005`)
public struct LispChecker: Sendable {
    public struct FormRule: Sendable, Hashable {
        public let minArgs: Int
        public let maxArgs: Int?
        public let quotesArguments: Bool

        public init(minArgs: Int = 0, maxArgs: Int? = nil, quotesArguments: Bool = false) {
            self.minArgs = Swift.max(0, minArgs)
            self.maxArgs = maxArgs
            self.quotesArguments = quotesArguments
        }
    }

    public struct Schema: Sendable {
        public var forms: [String: FormRule]
        public var builtins: Set<String>
        public var checkUndefinedSymbols: Bool
        public var warnUnusedLocals: Bool
        public var disallowEmptyLists: Bool
        public var identifierPattern: Pattern?

        public init(
            forms: [String: FormRule] = [:],
            builtins: Set<String> = [],
            checkUndefinedSymbols: Bool = true,
            warnUnusedLocals: Bool = true,
            disallowEmptyLists: Bool = true,
            identifierPattern: Pattern? = nil
        ) {
            self.forms = forms
            self.builtins = builtins
            self.checkUndefinedSymbols = checkUndefinedSymbols
            self.warnUnusedLocals = warnUnusedLocals
            self.disallowEmptyLists = disallowEmptyLists
            self.identifierPattern = identifierPattern
        }

        /// Standard TinyScheme / R5RS core schema.
        public static let schemeCore = Self(
            forms: [
                "quote": FormRule(minArgs: 1, maxArgs: 1, quotesArguments: true),
                "if": FormRule(minArgs: 2, maxArgs: 3),
                "begin": FormRule(minArgs: 0),
                "when": FormRule(minArgs: 2),
                "unless": FormRule(minArgs: 2),
                "and": FormRule(minArgs: 0),
                "or": FormRule(minArgs: 0),
                "not": FormRule(minArgs: 1, maxArgs: 1)
            ],
            builtins: [
                "+", "-", "*", "/", "=", "<", "<=", ">", ">=",
                "eq?", "equal?", "null?", "pair?", "list", "cons", "car", "cdr",
                "string-append", "string-length", "substring", "regex-quote"
            ]
        )
    }

    /// Runs non-recursive static verification over `document` under `schema`, returning combined parse + semantic diagnostics.
    public static func check(_ document: LispDocument, schema: Schema = .schemeCore) -> [LispDiagnostic] {
        var runner = Runner(document: document, schema: schema)
        runner.run()
        return document.diagnostics + runner.diagnostics
    }
}
