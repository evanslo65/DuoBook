enum AccountKind: Equatable {
    case asset(isCash: Bool)
    case liability
    case equity
    case income
    case expense

    var isCash: Bool { self == .asset(isCash: true) }

    var isBalanceSheetAccount: Bool {
        switch self {
        case .asset, .liability, .equity: true
        case .income, .expense: false
        }
    }
}
