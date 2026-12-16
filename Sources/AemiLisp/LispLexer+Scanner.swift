internal import AemiKernels

extension LispLexer {
    struct Scanner {
        let bytes: [UInt8]
        let dialect: LispDialect
        let includeTrivia: Bool
        var cursor: Int = 0
        var tokens: [LispToken] = []
        var diagnostics: [LispDiagnostic] = []

        init(bytes: [UInt8], dialect: LispDialect, includeTrivia: Bool) {
            self.bytes = bytes
            self.dialect = dialect
            self.includeTrivia = includeTrivia
            tokens.reserveCapacity(bytes.count / 6 + 4)
        }

        mutating func scanAll() {
            while cursor < bytes.count {
                if tokens.count >= dialect.maxTokens {
                    report(
                        .inputTooLarge,
                        "Input has more than maxTokens (\(dialect.maxTokens)) tokens.",
                        start: cursor,
                        end: cursor
                    )
                    cursor = bytes.count
                    break
                }
                scanOne()
            }
            tokens.append(LispToken(kind: .eof, start: UInt32(cursor), length: 0))
        }

        private mutating func scanOne() {
            let start = cursor
            let byte = bytes[cursor]
            if isAsciiWhitespace(byte) {
                scanWhitespace(from: start)
                return
            }
            switch byte {
                case 0x3B:
                    scanLineComment(from: start)
                case 0x28:
                    cursor += 1
                    emit(.leftParen, start: start, end: cursor)
                case 0x29:
                    cursor += 1
                    emit(.rightParen, start: start, end: cursor)
                case 0x5B where dialect.allowsSquareBracketLists:
                    cursor += 1
                    emit(.leftBracket, start: start, end: cursor)
                case 0x5D where dialect.allowsSquareBracketLists:
                    cursor += 1
                    emit(.rightBracket, start: start, end: cursor)
                case 0x27 where dialect.allowsQuoteShorthands:
                    cursor += 1
                    emit(.quote, start: start, end: cursor)
                case 0x60 where dialect.allowsQuoteShorthands:
                    cursor += 1
                    emit(.quasiquote, start: start, end: cursor)
                case 0x2C where dialect.allowsQuoteShorthands:
                    if cursor + 1 < bytes.count, bytes[cursor + 1] == 0x40 {
                        cursor += 2
                        emit(.unquoteSplicing, start: start, end: cursor)
                    } else {
                        cursor += 1
                        emit(.unquote, start: start, end: cursor)
                    }
                case 0x22:
                    scanQuotedString(from: start, isHashRaw: false)
                case 0x23:
                    scanHashForm(from: start)
                default:
                    scanAtom(from: start)
            }
        }

        mutating func emit(_ kind: LispToken.Kind, flags: LispToken.Flags = [], start: Int, end: Int) {
            tokens.append(
                LispToken(
                    kind: kind,
                    flags: flags,
                    start: UInt32(start),
                    length: UInt32(Swift.max(0, end - start))
                )
            )
        }

        mutating func report(_ code: LispDiagnostic.Code, _ message: String, start: Int, end: Int, hint: String? = nil)
        {
            diagnostics.append(
                LispDiagnostic(
                    severity: .error,
                    code: code,
                    message: message,
                    span: LispByteSpan(start: start, length: Swift.max(0, end - start), totalBytes: bytes.count),
                    hint: hint
                )
            )
        }

        /// Shared SIMD `AemiKernels.ByteSet` run scanner (`matching == true` stops at first byte in `set`; `false` stops at first byte NOT in `set`).
        mutating func scanByteSet(_ set: AemiKernels.ByteSet?, matching: Bool) {
            if let set {
                let start = cursor
                let count = bytes.count - start
                let step = bytes.withUnsafeBufferPointer { buf -> Int in
                    guard let base = buf.baseAddress else { return 0 }
                    if matching {
                        return unsafe AemiKernels.firstIndex(inSet: set, base: base.advanced(by: start), count: count)
                    }
                    return unsafe AemiKernels.firstIndex(notInSet: set, base: base.advanced(by: start), count: count)
                }
                cursor += step
            }
        }

        private mutating func scanWhitespace(from start: Int) {
            scanByteSet(LispLexer.whitespaceSet, matching: false)
            while cursor < bytes.count, isAsciiWhitespace(bytes[cursor]) { cursor += 1 }
            if includeTrivia { emit(.whitespace, start: start, end: cursor) }
        }

        private mutating func scanLineComment(from start: Int) {
            cursor += 1
            while cursor < bytes.count, bytes[cursor] != 0x0A, bytes[cursor] != 0x0D {
                cursor += 1
            }
            if includeTrivia { emit(.lineComment, start: start, end: cursor) }
        }

        func isAsciiWhitespace(_ b: UInt8) -> Bool {
            b == 0x20 || b == 0x0A || b == 0x09 || b == 0x0D || b == 0x0B || b == 0x0C
        }

        func isDelimiter(_ b: UInt8) -> Bool {
            if isAsciiWhitespace(b) || b == 0x28 || b == 0x29 || b == 0x22 || b == 0x3B { return true }
            if dialect.allowsSquareBracketLists, b == 0x5B || b == 0x5D { return true }
            if dialect.allowsQuoteShorthands, b == 0x27 || b == 0x60 || b == 0x2C { return true }
            return false
        }
    }
}
