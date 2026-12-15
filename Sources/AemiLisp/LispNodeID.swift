/// Node index into `LispDocument.nodes` (`UInt32.max` represents `nil` in sibling links).
public struct LispNodeID: Sendable, Hashable, Codable {
    public static let none = Self(rawValue: .max)
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }
}
