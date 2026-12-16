extension LispFormatter {
    /// R7RS spellings for the values that have no decimal form, which the lexer reads back as floats.
    static func floatLiteral(_ value: Double) -> String {
        if value.isNaN { return "+nan.0" }
        if value.isInfinite { return value < 0 ? "-inf.0" : "+inf.0" }
        return String(value)
    }

    /// `#\\` and the character, a name for the whitespace and control characters, or `#\\x` and its hex digits for any other that is not text.
    static func characterLiteral(_ scalar: Unicode.Scalar) -> String {
        switch scalar {
            case " ": return "#\\space"
            case "\n": return "#\\newline"
            case "\t": return "#\\tab"
            case "\r": return "#\\return"
            case "\0": return "#\\null"
            default: break
        }
        let printableASCII = scalar.value > 0x20 && scalar.value < 0x7F
        let printable =
            scalar.value >= 0x80 && !scalar.properties.isWhitespace && scalar.properties.generalCategory != .control
        if printableASCII || printable { return "#\\" + String(Character(scalar)) }
        return "#\\x" + String(scalar.value, radix: 16)
    }

    /// A `#"..."` literal holds raw text in which a backslash and the byte after it are one unit, so that `\"` does not end it. Units
    /// are copied as they are, a lone quote gets a backslash, and a backslash that would end the literal is doubled: text the lexer read
    /// formats back to exactly the source it came from.
    static func escapeHashString(_ value: String) -> String {
        var out = "#\""
        out.reserveCapacity(value.utf8.count + 4)
        var pairedNext = false
        for scalar in value.unicodeScalars {
            if pairedNext {
                out.unicodeScalars.append(scalar)
                pairedNext = false
            } else if scalar == "\\" {
                out.append("\\")
                pairedNext = true
            } else if scalar == "\"" {
                out.append("\\\"")
            } else {
                out.unicodeScalars.append(scalar)
            }
        }
        if pairedNext { out.append("\\") }
        out.append("\"")
        return out
    }
}
