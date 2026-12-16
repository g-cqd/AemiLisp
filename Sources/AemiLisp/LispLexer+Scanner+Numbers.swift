extension LispLexer.Scanner {
    mutating func classifyHashAtom(from start: Int, end: Int) {
        let slice = bytes[start ..< end]
        if slice.elementsEqual([0x23, 0x74]) || slice.elementsEqual(Array("#true".utf8)) {
            emit(.booleanTrue, start: start, end: end)
            return
        }
        if slice.elementsEqual([0x23, 0x66]) || slice.elementsEqual(Array("#false".utf8)) {
            emit(.booleanFalse, start: start, end: end)
            return
        }
        if dialect.allowsRadixNumbers, slice.count >= 3,
            let radix = radixBase(slice[start + 1])
        {
            if isValidRadixDigits(bytes[(start + 2) ..< end], radix: radix) {
                guard LispNumbers.int64(slice) != nil else {
                    reportIntegerOverflow(start: start, end: end)
                    return
                }
                emit(.integer, flags: [.hasRadixPrefix], start: start, end: end)
            } else {
                report(.invalidNumberLiteral, "Invalid radix-\(radix) integer literal.", start: start, end: end)
                emit(.unknown, start: start, end: end)
            }
            return
        }
        report(.unknownCharacter, "Unrecognized '#' reader token.", start: start, end: end)
        emit(.unknown, start: start, end: end)
    }

    mutating func scanAtom(from start: Int) {
        if bytes[start] < 0x20 || bytes[start] == 0x7F || bytes[start] == 0x5C {
            cursor = start + 1
            report(.unknownCharacter, "Unexpected character in S-expression.", start: start, end: cursor)
            emit(.unknown, start: start, end: cursor)
            return
        }
        cursor = start
        advanceToDelimiter()
        let end = cursor
        let slice = bytes[start ..< end]
        if slice.count == 1, slice[start] == 0x2E, dialect.allowsDottedPairs {
            emit(.dot, start: start, end: end)
            return
        }
        switch classifyNumericOrSymbol(slice) {
            case .integer:
                if LispNumbers.int64(slice) == nil {
                    reportIntegerOverflow(start: start, end: end)
                } else {
                    emit(.integer, start: start, end: end)
                }
            case .float: emit(.float, start: start, end: end)
            case .invalidNumber:
                report(.invalidNumberLiteral, "Malformed numeric literal.", start: start, end: end)
                emit(.unknown, start: start, end: end)
            case .symbol: emit(.symbol, start: start, end: end)
        }
    }

    private mutating func reportIntegerOverflow(start: Int, end: Int) {
        report(.invalidNumberLiteral, "Integer literal does not fit in 64 bits.", start: start, end: end)
        emit(.unknown, start: start, end: end)
    }

    private enum AtomClass { case integer, float, invalidNumber, symbol }

    private func classifyNumericOrSymbol(_ slice: ArraySlice<UInt8>) -> AtomClass {
        guard let first = slice.first else { return .symbol }
        if dialect.allowsFloats, LispNumbers.specialFloat(slice) != nil { return .float }
        var idx = slice.startIndex
        if first == 0x2B || first == 0x2D {
            guard slice.count > 1 else { return .symbol }
            let second = slice[idx + 1]
            guard isDecimalDigit(second) || (second == 0x2E && slice.count > 2 && isDecimalDigit(slice[idx + 2])) else {
                return .symbol
            }
            idx += 1
        } else if !isDecimalDigit(first) {
            return .symbol
        }
        return classifyUnsignedNumber(slice, from: idx)
    }

    private func classifyUnsignedNumber(_ slice: ArraySlice<UInt8>, from startIdx: Int) -> AtomClass {
        var idx = startIdx
        if dialect.allowsRadixNumbers, idx + 1 < slice.endIndex, slice[idx] == 0x30,
            slice[idx + 1] == 0x78 || slice[idx + 1] == 0x58
        {
            let hexDigits = slice[(idx + 2)...]
            return (!hexDigits.isEmpty && hexDigits.allSatisfy(isHexDigit)) ? .integer : .invalidNumber
        }
        var sawDot = false
        var sawExp = false
        var sawDigit = false
        while idx < slice.endIndex {
            let b = slice[idx]
            if isDecimalDigit(b) {
                sawDigit = true
            } else if b == 0x2E, dialect.allowsFloats, !sawDot, !sawExp {
                sawDot = true
            } else if b == 0x65 || b == 0x45, dialect.allowsFloats, sawDigit, !sawExp {
                sawExp = true
                sawDigit = false
                if idx + 1 < slice.endIndex, slice[idx + 1] == 0x2B || slice[idx + 1] == 0x2D { idx += 1 }
            } else {
                return .invalidNumber
            }
            idx += 1
        }
        guard sawDigit else { return .invalidNumber }
        return (sawDot || sawExp) ? .float : .integer
    }

    private func radixBase(_ ch: UInt8) -> Int? {
        switch ch {
            case 0x78, 0x58: 16
            case 0x64, 0x44: 10
            case 0x6F, 0x4F: 8
            case 0x62, 0x42: 2
            default: nil
        }
    }

    private func isValidRadixDigits(_ slice: ArraySlice<UInt8>, radix: Int) -> Bool {
        guard !slice.isEmpty else { return false }
        var idx = slice.startIndex
        if slice[idx] == 0x2B || slice[idx] == 0x2D {
            idx += 1
            guard idx < slice.endIndex else { return false }
        }
        for b in slice[idx...] {
            let ok: Bool =
                switch radix {
                    case 2: b == 0x30 || b == 0x31
                    case 8: b >= 0x30 && b <= 0x37
                    case 10: isDecimalDigit(b)
                    case 16: isHexDigit(b)
                    default: false
                }
            if !ok { return false }
        }
        return true
    }

    func isDecimalDigit(_ b: UInt8) -> Bool { b >= 0x30 && b <= 0x39 }
    func isHexDigit(_ b: UInt8) -> Bool {
        (b >= 0x30 && b <= 0x39) || (b >= 0x61 && b <= 0x66) || (b >= 0x41 && b <= 0x46)
    }
}
