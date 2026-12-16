extension LispLexer.Scanner {
    mutating func scanQuotedString(from start: Int, isHashRaw: Bool) {
        cursor = isHashRaw ? start + 2 : start + 1
        var hasEscapes = false
        while cursor < bytes.count {
            let b = bytes[cursor]
            if b == 0x22 {
                cursor += 1
                let flags: LispToken.Flags = hasEscapes ? [.hasEscapes] : []
                emit(isHashRaw ? .hashString : .string, flags: flags, start: start, end: cursor)
                return
            }
            if b == 0x5C {
                hasEscapes = true
                let escStart = cursor
                cursor += 1
                guard cursor < bytes.count else { break }
                if !isHashRaw {
                    validateStringEscape(at: escStart)
                } else {
                    cursor += 1
                }
                continue
            }
            if !isHashRaw, b == 0x00 {
                report(.unknownCharacter, "NUL byte inside string literal.", start: cursor, end: cursor + 1)
            }
            cursor += 1
        }
        report(
            isHashRaw ? .unterminatedHashString : .unterminatedString,
            isHashRaw ? "Unterminated #\"...\" literal." : "Unterminated string literal.",
            start: start,
            end: cursor
        )
        emit(isHashRaw ? .hashString : .string, start: start, end: cursor)
    }

    private mutating func validateStringEscape(at escStart: Int) {
        let ch = bytes[cursor]
        cursor += 1
        switch ch {
            case 0x22, 0x5C, 0x6E, 0x72, 0x74, 0x30, 0x61, 0x62, 0x66, 0x76, 0x2F:
                return
            case 0x78:
                guard cursor + 1 < bytes.count, isHexDigit(bytes[cursor]), isHexDigit(bytes[cursor + 1]) else {
                    report(
                        .invalidHexEscape,
                        "Expected two hexadecimal digits after \\x.",
                        start: escStart,
                        end: cursor
                    )
                    return
                }
                cursor += 2
            default:
                report(
                    .invalidEscapeSequence,
                    "Invalid escape sequence in string literal.",
                    start: escStart,
                    end: cursor
                )
        }
    }

    mutating func scanHashForm(from start: Int) {
        guard start + 1 < bytes.count else {
            cursor += 1
            report(.unexpectedEOF, "Unexpected end of input after '#'.", start: start, end: cursor)
            emit(.unknown, start: start, end: cursor)
            return
        }
        let next = bytes[start + 1]
        if next == 0x7C, dialect.allowsBlockComments {
            scanBlockComment(from: start)
            return
        }
        if next == 0x22, dialect.allowsHashStringLiterals {
            scanQuotedString(from: start, isHashRaw: true)
            return
        }
        if next == 0x28, dialect.allowsVectors {
            cursor = start + 2
            emit(.vectorOpen, start: start, end: cursor)
            return
        }
        if next == 0x5C, dialect.allowsCharacterLiterals {
            scanCharacterLiteral(from: start)
            return
        }
        cursor = start + 1
        advanceToDelimiter()
        classifyHashAtom(from: start, end: cursor)
    }

    /// `#\\` and then one character, whatever it is (`#\\(`, `#\\ `, `#\\;`), then the rest of a name such as `space` or `x41`.
    private mutating func scanCharacterLiteral(from start: Int) {
        cursor = start + 2
        guard cursor < bytes.count else {
            report(.unexpectedEOF, "Unexpected end of input after '#\\'.", start: start, end: cursor)
            emit(.unknown, start: start, end: cursor)
            return
        }
        let lead = bytes[cursor]
        let width = lead >= 0xF0 ? 4 : (lead >= 0xE0 ? 3 : (lead >= 0xC0 ? 2 : 1))
        cursor = Swift.min(bytes.count, cursor + width)
        while cursor < bytes.count, !isDelimiter(bytes[cursor]) { cursor += 1 }
        guard LispNumbers.character(bytes[(start + 2) ..< cursor]) != nil else {
            report(.unknownCharacter, "Unknown character literal.", start: start, end: cursor)
            emit(.unknown, start: start, end: cursor)
            return
        }
        emit(.character, start: start, end: cursor)
    }

    private mutating func scanBlockComment(from start: Int) {
        cursor = start + 2
        var depth = 1
        while cursor < bytes.count, depth > 0 {
            if cursor + 1 < bytes.count, bytes[cursor] == 0x23, bytes[cursor + 1] == 0x7C {
                depth = LispBounds.nextCommentDepth(depth: depth, delta: 1)
                cursor += 2
            } else if cursor + 1 < bytes.count, bytes[cursor] == 0x7C, bytes[cursor + 1] == 0x23 {
                depth = LispBounds.nextCommentDepth(depth: depth, delta: -1)
                cursor += 2
            } else {
                cursor += 1
            }
        }
        if depth != 0 {
            report(.unterminatedBlockComment, "Unterminated #| ... |# block comment.", start: start, end: cursor)
        }
        if includeTrivia { emit(.blockComment, start: start, end: cursor) }
    }

    mutating func advanceToDelimiter() {
        scanByteSet(LispLexer.atomDelimiterSet, matching: true)
        while cursor < bytes.count, !isDelimiter(bytes[cursor]) {
            cursor += 1
        }
    }
}
