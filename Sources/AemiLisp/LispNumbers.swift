/// Byte-level literal decoding shared by the lexer (to validate) and `LispDocument` (to read values), so the two can never disagree.
enum LispNumbers {
    /// Decodes a decimal, `0x…`, or `#x`/`#o`/`#b`/`#d` integer literal, with an optional sign, or nil when it is malformed or
    /// does not fit in `Int64`.
    static func int64(_ text: ArraySlice<UInt8>) -> Int64? {
        var idx = text.startIndex
        let end = text.endIndex
        var radix: UInt64 = 10
        var negative = false
        if end - idx >= 3, text[idx] == 0x23 {
            switch text[idx + 1] {
                case 0x78, 0x58: radix = 16
                case 0x6F, 0x4F: radix = 8
                case 0x62, 0x42: radix = 2
                case 0x64, 0x44: radix = 10
                default: return nil
            }
            idx += 2
            consumeSign(text, &idx, &negative)
        } else {
            consumeSign(text, &idx, &negative)
            if end - idx >= 2, text[idx] == 0x30, text[idx + 1] == 0x78 || text[idx + 1] == 0x58 {
                radix = 16
                idx += 2
            }
        }
        guard idx < end else { return nil }
        var magnitude: UInt64 = 0
        while idx < end {
            guard let digit = digitValue(text[idx]), UInt64(digit) < radix else { return nil }
            let (scaled, scaleOverflow) = magnitude.multipliedReportingOverflow(by: radix)
            let (sum, addOverflow) = scaled.addingReportingOverflow(UInt64(digit))
            if scaleOverflow || addOverflow { return nil }
            magnitude = sum
            idx += 1
        }
        if negative {
            guard magnitude <= UInt64(Int64.max) + 1 else { return nil }
            return Int64(truncatingIfNeeded: 0 &- magnitude)
        }
        return magnitude <= UInt64(Int64.max) ? Int64(magnitude) : nil
    }

    /// R7RS `+inf.0`, `-inf.0`, `+nan.0`, and `-nan.0`.
    static func specialFloat(_ text: ArraySlice<UInt8>) -> Double? {
        switch String(decoding: text, as: UTF8.self) {
            case "+inf.0": Double.infinity
            case "-inf.0": -Double.infinity
            case "+nan.0", "-nan.0": Double.nan
            default: nil
        }
    }

    /// The scalar a `#\…` literal names (the text after `#\`): one character, a name such as `space`, or `x` and 1–6 hex digits.
    static func character(_ body: ArraySlice<UInt8>) -> Unicode.Scalar? {
        let text = String(decoding: body, as: UTF8.self)
        let scalars = Array(text.unicodeScalars)
        if scalars.count == 1 { return scalars[0] }
        if let named = namedCharacter(text) { return named }
        guard scalars.count >= 2, scalars.count <= 7, scalars[0] == "x" else { return nil }
        var value: UInt32 = 0
        for scalar in scalars.dropFirst() {
            guard scalar.isASCII, let digit = digitValue(UInt8(scalar.value)), digit < 16 else { return nil }
            value = value << 4 | UInt32(digit)
        }
        return Unicode.Scalar(value)
    }

    private static func namedCharacter(_ name: String) -> Unicode.Scalar? {
        switch name {
            case "space": " "
            case "newline", "linefeed": "\n"
            case "tab": "\t"
            case "return": "\r"
            case "nul", "null": "\0"
            case "alarm": "\u{07}"
            case "backspace": "\u{08}"
            case "delete", "rubout": "\u{7F}"
            case "escape", "altmode": "\u{1B}"
            default: nil
        }
    }

    private static func consumeSign(_ text: ArraySlice<UInt8>, _ idx: inout Int, _ negative: inout Bool) {
        guard idx < text.endIndex, text[idx] == 0x2B || text[idx] == 0x2D else { return }
        negative = text[idx] == 0x2D
        idx += 1
    }

    private static func digitValue(_ byte: UInt8) -> UInt8? {
        switch byte {
            case 0x30 ... 0x39: byte - 0x30
            case 0x61 ... 0x66: byte - 0x61 + 10
            case 0x41 ... 0x46: byte - 0x41 + 10
            default: nil
        }
    }
}
