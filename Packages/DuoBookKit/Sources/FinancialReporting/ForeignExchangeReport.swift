import FinancialCore
import Foundation
import LedgerDomain

public struct FXQuote: Equatable, Sendable {
    public let date: AccountingDate
    public let rate: ExchangeRate

    public init(date: AccountingDate, rate: ExchangeRate) {
        self.date = date
        self.rate = rate
    }
}

public struct FXValuation: Sendable {
    public struct Position: Identifiable, Sendable {
        public let id: AccountID
        public let native: Money
        public let carrying: Money
        public let market: Money
        public let adjustment: Money
        public let isLiability: Bool
        public let quoteDate: AccountingDate
        public let usesEarlierQuote: Bool
    }

    public let positions: [Position]
    public let adjustment: Money
    public let cashAdjustment: Money
}

public struct ForeignExchangeReport: Sendable {
    public let opening: FXValuation
    public let closing: FXValuation
    public let realized: Money
    public let unrealizedChange: Money
    public let net: Money
}
