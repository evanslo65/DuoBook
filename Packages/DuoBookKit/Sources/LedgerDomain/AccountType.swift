public enum AccountType: String, CaseIterable, Codable, Sendable {
    case asset
    case liability
    case equity
    case income
    case expense

    public var normalSide: PostingSide {
        switch self {
        case .asset, .expense: .debit
        case .liability, .equity, .income: .credit
        }
    }
}
