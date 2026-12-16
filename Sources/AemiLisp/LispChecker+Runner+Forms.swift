extension LispChecker.Runner {
    mutating func evaluateList(_ id: LispNodeID, work: inout [Step]) {
        let kids = document.children(of: id)
        guard let head = kids.first else {
            if schema.disallowEmptyLists {
                emit(.error, .emptyFormDisallowed, "Empty list () is not allowed here.", at: document[id].span)
            }
            return
        }
        guard document[head].kind == .symbol else {
            enqueueReversed(kids, into: &work)
            return
        }
        let headName = document.rawText(of: head)
        switch headName {
            case "define": evaluateDefine(id: id, kids: kids, work: &work)
            case "lambda": evaluateLambda(id: id, kids: kids, work: &work)
            case "let": evaluateLet(id: id, kids: kids, work: &work)
            case "let*": evaluateRecursiveLet("let*", sequential: true, id: id, kids: kids, work: &work)
            case "letrec", "letrec*": evaluateRecursiveLet(headName, sequential: false, id: id, kids: kids, work: &work)
            default:
                evaluateApplication(id: id, head: head, headName: headName, args: Array(kids.dropFirst()), work: &work)
        }
    }

    // @dl:disable structural-clone -- define and lambda read different headers (a name and parameters, or parameters alone) into one parameter scope
    private mutating func requireHeadAndBody(_ form: String, id: LispNodeID, kids: [LispNodeID]) -> LispNodeID? {
        guard kids.count >= 3 else {
            emit(.error, .malformedSpecialForm, "'\(form)' requires a header and body.", at: document[id].span)
            return nil
        }
        return kids[1]
    }

    private mutating func evaluateDefine(id: LispNodeID, kids: [LispNodeID], work: inout [Step]) {
        guard let target = requireHeadAndBody("define", id: id, kids: kids) else { return }
        let isTop = scopes.count == 1
        if document[target].kind == .symbol {
            if !isTop { bind(name: document.rawText(of: target), span: document[target].span, isTopLevel: false) }
            if kids.count > 3 {
                emit(
                    .error,
                    .arityMismatch,
                    "Variable 'define' takes a single value expression.",
                    at: document[id].span
                )
            }
            work.append(.eval(kids[2]))
            return
        }
        let targetKids = document.children(of: target)
        let isHeader = document[target].kind == .list || document[target].kind == .dottedList
        guard isHeader, let fnSym = targetKids.first, document[fnSym].kind == .symbol else {
            emit(.error, .malformedSpecialForm, "Invalid 'define' target.", at: document[target].span)
            return
        }
        if !isTop { bind(name: document.rawText(of: fnSym), span: document[fnSym].span, isTopLevel: false) }
        openParameterScope(parameters: Array(targetKids.dropFirst()), body: kids.dropFirst(2), work: &work)
    }

    private mutating func evaluateLambda(id: LispNodeID, kids: [LispNodeID], work: inout [Step]) {
        guard let paramsNode = requireHeadAndBody("lambda", id: id, kids: kids) else { return }
        switch document[paramsNode].kind {
            case .symbol:
                openParameterScope(parameters: [paramsNode], body: kids.dropFirst(2), work: &work)
            case .list, .dottedList:
                openParameterScope(parameters: document.children(of: paramsNode), body: kids.dropFirst(2), work: &work)
            default:
                emit(.error, .malformedSpecialForm, "Invalid 'lambda' parameter list.", at: document[paramsNode].span)
        }
    }
    // @dl:enable structural-clone

    private mutating func openParameterScope(
        parameters: [LispNodeID],
        body: ArraySlice<LispNodeID>,
        work: inout [Step]
    ) {
        scopes.append([:])
        work.append(.popScope)
        for param in parameters {
            guard document[param].kind == .symbol else {
                emit(.error, .malformedSpecialForm, "Function parameter must be a symbol.", at: document[param].span)
                continue
            }
            bind(name: document.rawText(of: param), span: document[param].span, isTopLevel: false)
        }
        enqueueReversed(body, into: &work)
    }

    /// `(name value)` pairs of a binding list, reporting each malformed one.
    private mutating func letBindings(of list: LispNodeID, form: String) -> [(
        name: String, span: LispByteSpan, value: LispNodeID
    )] {
        var out: [(name: String, span: LispByteSpan, value: LispNodeID)] = []
        for pair in document.children(of: list) {
            let pairKids = document.children(of: pair)
            guard pairKids.count == 2, document[pairKids[0]].kind == .symbol else {
                emit(
                    .error,
                    .malformedSpecialForm,
                    "Each '\(form)' binding must be (name value).",
                    at: document[pair].span
                )
                continue
            }
            out.append((document.rawText(of: pairKids[0]), document[pairKids[0]].span, pairKids[1]))
        }
        return out
    }

    private func isBindingList(_ id: LispNodeID) -> Bool {
        document[id].kind == .list || document[id].kind == .bracketList
    }

    /// `(let ((x 1)) body)`, and the named `(let loop ((x 1)) body)`, whose name is bound in the body beside the variables.
    private mutating func evaluateLet(id: LispNodeID, kids: [LispNodeID], work: inout [Step]) {
        let named = kids.count >= 4 && document[kids[1]].kind == .symbol
        let listIndex = named ? 2 : 1
        guard kids.count >= listIndex + 2, isBindingList(kids[listIndex]) else {
            emit(.error, .malformedSpecialForm, "'let' requires a binding list and body.", at: document[id].span)
            return
        }
        let bindings = letBindings(of: kids[listIndex], form: "let")
        var bound = bindings.map { ($0.name, $0.span) }
        if named { bound.insert((document.rawText(of: kids[1]), document[kids[1]].span), at: 0) }
        work.append(.popScope)
        enqueueReversed(kids.dropFirst(listIndex + 1), into: &work)
        work.append(.pushLetScope(bound))
        enqueueReversed(bindings.map(\.value), into: &work)
    }

    /// `let*` (`sequential`) opens one scope per binding, so each value sees the bindings before it and a name may repeat. `letrec`
    /// opens one scope for all of them before any value is checked, so values may refer to each other.
    private mutating func evaluateRecursiveLet(
        _ form: String,
        sequential: Bool,
        id: LispNodeID,
        kids: [LispNodeID],
        work: inout [Step]
    ) {
        guard kids.count >= 3, isBindingList(kids[1]) else {
            emit(.error, .malformedSpecialForm, "'\(form)' requires a binding list and body.", at: document[id].span)
            return
        }
        let bindings = letBindings(of: kids[1], form: form)
        var steps: [Step] = []
        if sequential {
            for binding in bindings { steps += [.eval(binding.value), .pushLetScope([(binding.name, binding.span)])] }
        } else {
            steps = [.pushLetScope(bindings.map { ($0.name, $0.span) })] + bindings.map { .eval($0.value) }
        }
        steps += kids.dropFirst(2).map { .eval($0) }
        steps += Array(repeating: .popScope, count: sequential ? bindings.count : 1)
        work.append(contentsOf: steps.reversed())
    }

    private mutating func evaluateApplication(
        id: LispNodeID,
        head: LispNodeID,
        headName: String,
        args: [LispNodeID],
        work: inout [Step]
    ) {
        if let rule = schema.forms[headName] {
            if args.count < rule.minArgs || (rule.maxArgs.map { args.count > $0 } ?? false) {
                emit(
                    .error,
                    .arityMismatch,
                    "'\(headName)' expects \(rule.minArgs)..\(rule.maxArgs.map(String.init) ?? "*") arguments, got \(args.count).",
                    at: document[id].span
                )
            }
            if !rule.quotesArguments { enqueueReversed(args, into: &work) }
            return
        }
        checkSymbolUse(head)
        enqueueReversed(args, into: &work)
    }
}
