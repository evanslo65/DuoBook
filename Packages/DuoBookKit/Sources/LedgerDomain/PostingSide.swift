public enum PostingSide: String, Codable, Sendable {
    case debit
    case credit

    public init(validating rawValue: String) throws {
        guard let side = Self(rawValue: rawValue) else {
            throw PostingValidationError.invalidSide(rawValue)
        }
        self = side
    }

    public var opposite: Self {
        switch self {
        case .debit: .credit
        case .credit: .debit
        }
    }
}
