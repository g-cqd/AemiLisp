extension LispParser {
    struct Builder {
        let source: LispSource
        let tokens: [LispToken]
        let maxDepth: Int
        var diagnostics: [LispDiagnostic]
        var nodes: [LispNode] = []
        var roots: [LispNodeID] = []
        var stack: [OpenFrame] = []

        init(source: LispSource, tokens: [LispToken], diagnostics: [LispDiagnostic], maxDepth: Int) {
            self.source = source
            self.tokens = tokens
            self.diagnostics = diagnostics
            self.maxDepth = maxDepth
            nodes.reserveCapacity(tokens.count)
        }

        mutating func build() -> LispDocument {
            for token in tokens where !token.kind.isTrivia {
                if token.kind == .eof { break }
                consume(token)
            }
            closeUnfinishedFramesAtEOF()
            return LispDocument(source: source, nodes: nodes, roots: roots, diagnostics: diagnostics)
        }

        private mutating func consume(_ token: LispToken) {
            switch token.kind {
                case .leftParen: pushFrame(.list(close: .rightParen, nodeKind: .list), token: token)
                case .leftBracket: pushFrame(.list(close: .rightBracket, nodeKind: .bracketList), token: token)
                case .vectorOpen: pushFrame(.list(close: .rightParen, nodeKind: .vector), token: token)
                case .quote: pushFrame(.prefixMacro(nodeKind: .quote), token: token)
                case .quasiquote: pushFrame(.prefixMacro(nodeKind: .quasiquote), token: token)
                case .unquote: pushFrame(.prefixMacro(nodeKind: .unquote), token: token)
                case .unquoteSplicing: pushFrame(.prefixMacro(nodeKind: .unquoteSplicing), token: token)
                case .rightParen, .rightBracket: closeListFrame(with: token)
                case .dot: handleDot(token)
                case .symbol: attachCompleted(appendLeaf(.symbol, token: token))
                case .integer: attachCompleted(appendLeaf(.integer, token: token))
                case .float: attachCompleted(appendLeaf(.float, token: token))
                case .booleanTrue: attachCompleted(appendLeaf(.booleanTrue, token: token))
                case .booleanFalse: attachCompleted(appendLeaf(.booleanFalse, token: token))
                case .string: attachCompleted(appendLeaf(.string, token: token))
                case .hashString: attachCompleted(appendLeaf(.hashString, token: token))
                case .unknown, .whitespace, .lineComment, .blockComment, .eof: break
            }
        }

        private mutating func pushFrame(_ kind: FrameKind, token: LispToken) {
            guard LispBounds.depthWithinLimit(currentDepth: stack.count, maxDepth: maxDepth) == 1 else {
                report(.nestingLimitExceeded, "S-expression nesting exceeds maxDepth (\(maxDepth)).", span: token.span)
                return
            }
            stack.append(OpenFrame(kind: kind, startOffset: token.start))
        }

        private mutating func handleDot(_ token: LispToken) {
            guard let topIdx = stack.indices.last,
                case .list(_, let nodeKind) = stack[topIdx].kind,
                nodeKind == .list || nodeKind == .bracketList
            else {
                report(.invalidDottedPair, "Unexpected '.' outside a list.", span: token.span)
                return
            }
            if stack[topIdx].children.isEmpty || stack[topIdx].sawDot {
                report(.invalidDottedPair, "Dotted pair requires leading element and single '.'.", span: token.span)
                return
            }
            stack[topIdx].sawDot = true
            stack[topIdx].dotSpan = token.span
        }

        private mutating func closeListFrame(with token: LispToken) {
            while let top = stack.last, case .prefixMacro = top.kind {
                _ = stack.popLast()
                report(.expectedExpression, "Expected expression after quote/unquote shorthand.", span: token.span)
            }
            guard let frame = stack.popLast(), case .list(let expectedClose, let baseKind) = frame.kind else {
                report(.unexpectedCloseDelimiter, "Unmatched closing delimiter.", span: token.span)
                return
            }
            if expectedClose != token.kind {
                report(.expectedCloseDelimiter, "Mismatched closing delimiter.", span: token.span)
            }
            var finalKind = baseKind
            if frame.sawDot {
                if frame.afterDotCount != 1 {
                    report(
                        .invalidDottedPair,
                        "Expected one expression after '.' in dotted pair.",
                        span: frame.dotSpan ?? LispByteSpan(start: frame.startOffset, end: frame.startOffset)
                    )
                }
                finalKind = .dottedList
            }
            let span = LispByteSpan(start: frame.startOffset, end: token.span.end)
            attachCompleted(appendContainer(finalKind, span: span, children: frame.children))
        }

        private mutating func attachCompleted(_ nodeID: LispNodeID) {
            var current = nodeID
            while let top = stack.last, case .prefixMacro(let macroKind) = top.kind {
                _ = stack.popLast()
                let span = LispByteSpan(start: top.startOffset, end: nodes[Int(current.rawValue)].spanEnd)
                current = appendContainer(macroKind, span: span, children: [current])
            }
            if let parentIdx = stack.indices.last {
                stack[parentIdx].children.append(current)
                if stack[parentIdx].sawDot { stack[parentIdx].afterDotCount += 1 }
            } else {
                roots.append(current)
            }
        }

        private mutating func closeUnfinishedFramesAtEOF() {
            let eofOffset = UInt32(source.bytes.count)
            while let frame = stack.popLast() {
                let span = LispByteSpan(start: frame.startOffset, end: eofOffset)
                switch frame.kind {
                    case .list(_, let baseKind):
                        report(.expectedCloseDelimiter, "Unclosed list reached end of input.", span: span)
                        attachCompleted(appendContainer(baseKind, span: span, children: frame.children))
                    case .prefixMacro:
                        report(.expectedExpression, "Dangling quote/unquote at end of input.", span: span)
                }
            }
        }

        private mutating func appendLeaf(_ kind: LispNode.Kind, token: LispToken) -> LispNodeID {
            let id = LispNodeID(rawValue: UInt32(nodes.count))
            nodes.append(LispNode(kind: kind, flags: token.flags, span: token.span))
            return id
        }

        private mutating func appendContainer(
            _ kind: LispNode.Kind,
            span: LispByteSpan,
            children: [LispNodeID]
        ) -> LispNodeID {
            if children.count >= 2 {
                for idx in 0 ..< (children.count - 1) {
                    let pos = Int(children[idx].rawValue)
                    let old = nodes[pos]
                    nodes[pos] = LispNode(
                        kind: old.kind,
                        flags: old.flags,
                        span: old.span,
                        firstChild: old.firstChild,
                        nextSibling: children[idx + 1]
                    )
                }
            }
            let id = LispNodeID(rawValue: UInt32(nodes.count))
            nodes.append(LispNode(kind: kind, span: span, firstChild: children.first ?? .none))
            return id
        }

        private mutating func report(_ code: LispDiagnostic.Code, _ message: String, span: LispByteSpan) {
            diagnostics.append(LispDiagnostic(severity: .error, code: code, message: message, span: span))
        }
    }
}
