import FinancialCore

/// Reporting classifications chosen for a chart and statement date.
public struct ReportPresentation: Sendable {
    public enum Liquidity: Sendable {
        case current
        case noncurrent
        /// The signed current portion. The remainder is noncurrent.
        case split(current: Money)
    }

    public enum IncomeCategory: CaseIterable, Sendable {
        case regular
        case investment
        case other
    }

    public let liquidity: [AccountID: Liquidity]
    public let incomeCategories: [AccountID: IncomeCategory]
    public let creditCards: Set<AccountID>

    public init(
        liquidity: [AccountID: Liquidity] = [:],
        incomeCategories: [AccountID: IncomeCategory] = [:],
        creditCards: Set<AccountID> = []
    ) {
        self.liquidity = liquidity
        self.incomeCategories = incomeCategories
        self.creditCards = creditCards
    }
}
