/// Typed error thrown by strict `AemiLisp` APIs when diagnostics contain one or more errors.
public struct LispError: Error, Sendable, Equatable, CustomStringConvertible {
    public let diagnostics: [LispDiagnostic]

    public init(_ diagnostics: [LispDiagnostic]) {
        self.diagnostics = diagnostics
    }

    public var description: String {
        diagnostics.map(\.description).joined(separator: "\n")
    }
}
