/// Declarative result builder for constructing S-expressions in Swift.
@resultBuilder
public enum LispBuilder {
    public static func buildBlock(_ components: [LispValue]...) -> [LispValue] {
        components.flatMap { $0 }
    }
    public static func buildExpression(_ value: LispValue) -> [LispValue] { [value] }
    public static func buildExpression(_ values: [LispValue]) -> [LispValue] { values }
    public static func buildOptional(_ component: [LispValue]?) -> [LispValue] { component ?? [] }
    public static func buildEither(first component: [LispValue]) -> [LispValue] { component }
    public static func buildEither(second component: [LispValue]) -> [LispValue] { component }
    public static func buildArray(_ components: [[LispValue]]) -> [LispValue] { components.flatMap { $0 } }
}
