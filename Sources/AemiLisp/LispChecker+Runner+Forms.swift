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
            default:
                evaluateApplication(id: id, head: head, headName: headName, args: Array(kids.dropFirst()), work: &work)
        }
    }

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
        guard document[target].kind == .list, let fnSym = targetKids.first, document[fnSym].kind == .symbol else {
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

    private mutating func evaluateLet(id: LispNodeID, kids: [LispNodeID], work: inout [Step]) {
        guard kids.count >= 3, document[kids[1]].kind == .list || document[kids[1]].kind == .bracketList else {
            emit(.error, .malformedSpecialForm, "'let' requires a binding list and body.", at: document[id].span)
            return
        }
        var boundSymbols: [(String, LispByteSpan)] = []
        var initExprs: [LispNodeID] = []
        for pair in document.children(of: kids[1]) {
            let pairKids = document.children(of: pair)
            guard pairKids.count == 2, document[pairKids[0]].kind == .symbol else {
                emit(.error, .malformedSpecialForm, "Each 'let' binding must be (name value).", at: document[pair].span)
                continue
            }
            boundSymbols.append((document.rawText(of: pairKids[0]), document[pairKids[0]].span))
            initExprs.append(pairKids[1])
        }
        work.append(.popScope)
        enqueueReversed(kids.dropFirst(2), into: &work)
        work.append(.pushLetScope(boundSymbols))
        enqueueReversed(initExprs, into: &work)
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
