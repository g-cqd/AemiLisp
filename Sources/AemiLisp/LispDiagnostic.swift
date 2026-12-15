// @dl:disable near-clone -- diagnostic code table enumerates structured L0xx/P0xx/S0xx/W0xx raw identifiers
internal import AemiText

/// Structured lexer, parser, and static-checker diagnostic emitted by `AemiLisp`.
public struct LispDiagnostic: Sendable, Hashable, Codable, CustomStringConvertible {
    public enum Severity: String, Sendable, Hashable, Codable {
        case error
        case warning
        case note
    }

    public enum Code: String, Sendable, Hashable, Codable, CaseIterable {
        case unknownCharacter = "L001"
        case unterminatedString = "L002"
        case unterminatedHashString = "L003"
        case invalidEscapeSequence = "L004"
        case invalidNumberLiteral = "L005"
        case unexpectedEOF = "L006"
        case unterminatedBlockComment = "L007"
        case invalidHexEscape = "L008"
        case inputTooLarge = "L009"
        case expectedToken = "P001"
        case expectedExpression = "P002"
        case expectedCloseDelimiter = "P003"
        case unexpectedCloseDelimiter = "P004"
        case invalidDottedPair = "P005"
        case nestingLimitExceeded = "P006"
        case emptyFormDisallowed = "P007"
        case undefinedSymbol = "S001"
        case arityMismatch = "S002"
        case duplicateDefinition = "S003"
        case malformedSpecialForm = "S004"
        case invalidIdentifierPattern = "S005"
        case unusedBinding = "W001"
    }

    public let severity: Severity
    public let code: Code
    public let message: String
    public let span: LispByteSpan
    public let hint: String?

    public init(
        severity: Severity,
        code: Code,
        message: String,
        span: LispByteSpan,
        hint: String? = nil
    ) {
        self.severity = severity
        self.code = code
        self.message = message
        self.span = span
        self.hint = hint
    }

    public func format(in source: LispSource) -> String {
        let loc = source.location(of: span).start
        let prefix = source.path.map { "\($0):" } ?? ""
        let hintPart = hint.map { " (hint: \($0))" } ?? ""
        return "\(prefix)\(loc.line):\(loc.column): \(severity.rawValue) [\(code.rawValue)]: \(message)\(hintPart)"
    }

    public var description: String {
        "\(severity.rawValue) [\(code.rawValue)] @\(span.start)..<\(span.end): \(message)"
    }
}
// @dl:enable near-clone
