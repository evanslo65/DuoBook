/// A contra account keeps its reporting type and uses the opposite normal side.
public struct AccountClassification: Hashable, Codable, Sendable {
    public let type: AccountType
    public let normalSide: PostingSide

    public init(type: AccountType, normalSide: PostingSide? = nil) {
        self.type = type
        self.normalSide = normalSide ?? type.normalSide
    }

    public var isContra: Bool {
        normalSide != type.normalSide
    }
}
