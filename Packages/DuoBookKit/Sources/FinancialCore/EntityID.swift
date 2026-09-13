import Foundation

/// The tag prevents mixing entity types in Swift. Storage uses the original UUID alone.
public struct EntityID<Tag>: RawRepresentable, Hashable, Codable, Sendable {
    public let rawValue: UUID

    public init(rawValue: UUID) {
        self.rawValue = rawValue
    }

    public init() {
        self.init(rawValue: UUID())
    }

    public init(from decoder: any Decoder) throws {
        self.init(rawValue: try UUID(from: decoder))
    }

    public func encode(to encoder: any Encoder) throws {
        try rawValue.encode(to: encoder)
    }
}
