import FinancialCore
import Foundation

public struct InvestmentSecurity: Hashable, Codable, Identifiable, Sendable {
    public enum Kind: String, CaseIterable, Codable, Sendable { case stock, etf }

    public var id: String { "\(exchange):\(symbol)" }
    public let symbol: String
    public let exchange: String
    public let kind: Kind

    public init(symbol: String, exchange: String, kind: Kind) {
        self.symbol = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.exchange = exchange.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.kind = kind
    }
}

public struct InvestmentHolding: Hashable, Codable, Identifiable, Sendable {
    public let id: UUID
    public let security: InvestmentSecurity
    public let broker: String
    public let account: AccountID

    public init(id: UUID = UUID(), security: InvestmentSecurity, broker: String, account: AccountID) {
        self.id = id
        self.security = security
        self.broker = broker
        self.account = account
    }
}

public struct InvestmentQuote: Equatable, Codable, Sendable {
    public let security: String
    public let date: AccountingDate
    public let price: Decimal

    public init(security: String, date: AccountingDate, price: Decimal) {
        self.security = security
        self.date = date
        self.price = price
    }
}

public struct InvestmentPosition: Identifiable, Sendable {
    public var id: UUID { holding.id }
    public let holding: InvestmentHolding
    public let quantity: Decimal
    public let basis: Money
    public let realized: Money
    public let dividends: Money
    public let marketValue: Money?
    public let unrealized: Money?
    public let quoteDate: AccountingDate?
}
