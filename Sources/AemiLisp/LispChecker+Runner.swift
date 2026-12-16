internal import AemiInterner
internal import AemiRegex

extension LispChecker {
    struct Runner {
        struct Binding {
            let name: String
            let span: LispByteSpan
            var used: Bool
            let isTopLevel: Bool
        }

        enum Step {
            case eval(LispNodeID)
            case pushLetScope([(String, LispByteSpan)])
            case popScope
        }

        let document: LispDocument
        let schema: Schema
        let interner = Interner(hashing: .keyedForProcess)
        var scopes: [[Symbol: Binding]] = [[:]]
        var diagnostics: [LispDiagnostic] = []

        init(document: LispDocument, schema: Schema) {
            self.document = document
            self.schema = schema
        }

        mutating func run() {
            for root in document.roots { predeclareTopLevel(root) }
            var stack: [Step] = document.roots.reversed().map { .eval($0) }
            while let step = stack.popLast() {
                switch step {
                    case .eval(let id):
                        evaluateNode(id, work: &stack)
                    case .pushLetScope(let bindings):
                        scopes.append([:])
                        for (name, span) in bindings { bind(name: name, span: span, isTopLevel: false) }
                    case .popScope:
                        popLexicalScope()
                }
            }
        }

        private mutating func predeclareTopLevel(_ id: LispNodeID) {
            let node = document[id]
            guard node.kind == .list || node.kind == .bracketList else { return }
            let kids = document.children(of: id)
            guard kids.count >= 2, document[kids[0]].kind == .symbol, document.rawText(of: kids[0]) == "define" else {
                return
            }
            let target = kids[1]
            if document[target].kind == .symbol {
                bind(name: document.rawText(of: target), span: document[target].span, isTopLevel: true)
            } else if document[target].kind == .list || document[target].kind == .dottedList,
                let fnSym = document.children(of: target).first,
                document[fnSym].kind == .symbol
            {
                bind(name: document.rawText(of: fnSym), span: document[fnSym].span, isTopLevel: true)
            }
        }

        private mutating func evaluateNode(_ id: LispNodeID, work: inout [Step]) {
            let node = document[id]
            switch node.kind {
                case .symbol:
                    checkSymbolUse(id)
                case .quote, .integer, .float, .booleanTrue, .booleanFalse, .string, .hashString, .character:
                    break
                case .quasiquote:
                    evaluateQuasiquote(id, work: &work)
                case .unquote, .unquoteSplicing, .vector, .dottedList:
                    enqueueReversed(document.children(of: id), into: &work)
                case .list, .bracketList:
                    evaluateList(id, work: &work)
            }
        }

        /// Data under a quasiquote is not evaluated: only what is unquoted back to the outermost level is checked, in the current scope.
        private mutating func evaluateQuasiquote(_ id: LispNodeID, work: inout [Step]) {
            var pending: [(id: LispNodeID, level: Int)] = [(id, 0)]
            var unquoted: [LispNodeID] = []
            while let (node, level) = pending.popLast() {
                switch document[node].kind {
                    case .quasiquote:
                        for child in document.children(of: node) { pending.append((child, level + 1)) }
                    case .unquote, .unquoteSplicing:
                        for child in document.children(of: node) {
                            if level == 1 { unquoted.append(child) } else { pending.append((child, level - 1)) }
                        }
                    case .list, .bracketList, .vector, .dottedList, .quote:
                        for child in document.children(of: node) { pending.append((child, level)) }
                    default:
                        break
                }
            }
            for expression in unquoted { work.append(.eval(expression)) }
        }

        mutating func enqueueReversed(_ ids: some BidirectionalCollection<LispNodeID>, into work: inout [Step]) {
            for child in ids.reversed() { work.append(.eval(child)) }
        }

        mutating func bind(name: String, span: LispByteSpan, isTopLevel: Bool) {
            if let pattern = schema.identifierPattern, pattern.wholeMatch(in: name) == nil {
                emit(.error, .invalidIdentifierPattern, "Identifier '\(name)' violates schema pattern.", at: span)
            }
            let sym = interner.intern(name)
            let topIdx = scopes.count - 1
            if scopes[topIdx][sym] != nil {
                emit(.error, .duplicateDefinition, "Duplicate binding '\(name)' in same scope.", at: span)
                return
            }
            scopes[topIdx][sym] = Binding(name: name, span: span, used: isTopLevel, isTopLevel: isTopLevel)
        }

        mutating func checkSymbolUse(_ id: LispNodeID) {
            let name = document.rawText(of: id)
            let sym = interner.intern(name)
            for scopeIdx in scopes.indices.reversed() where scopes[scopeIdx][sym] != nil {
                scopes[scopeIdx][sym]?.used = true
                return
            }
            if schema.builtins.contains(name) || schema.forms[name] != nil { return }
            if schema.checkUndefinedSymbols {
                emit(.error, .undefinedSymbol, "Undefined symbol '\(name)'.", at: document[id].span)
            }
        }

        private mutating func popLexicalScope() {
            guard let popped = scopes.popLast(), schema.warnUnusedLocals else { return }
            for binding in popped.values where !binding.isTopLevel && !binding.used && !binding.name.hasPrefix("_") {
                emit(.warning, .unusedBinding, "Unused local binding '\(binding.name)'.", at: binding.span)
            }
        }

        mutating func emit(
            _ severity: LispDiagnostic.Severity,
            _ code: LispDiagnostic.Code,
            _ message: String,
            at span: LispByteSpan
        ) {
            diagnostics.append(LispDiagnostic(severity: severity, code: code, message: message, span: span))
        }
    }
}
