import FinancialCore
import Foundation

public struct IncomeStatement: Sendable {
    public struct CategoryTotals: Sendable {
        public let income: Money
        public let expenses: Money
        public let netIncome: Money
    }

    public let period: AccountingPeriod
    public let accounts: BalanceAggregation
    public let categories: [ReportPresentation.IncomeCategory: CategoryTotals]

    /// Regular net income divided by regular income when the denominator is positive.
    public var regularSavingsRate: Decimal? {
        guard let regular = categories[.regular], regular.income.minorUnits > 0 else { return nil }
        return Decimal(regular.netIncome.minorUnits) / Decimal(regular.income.minorUnits)
    }
    public let income: Money
    public let expenses: Money
    public let netIncome: Money
}
