import FinancialCore

public struct BalanceSheet: Sendable {
    public struct LiquidityTotals: Sendable {
        public let current: Money
        public let noncurrent: Money
        public let unclassified: Money
    }

    public let through: AccountingDate
    public let accounts: BalanceAggregation
    public let assets: Money
    public let liabilities: Money
    public let assetLiquidity: LiquidityTotals
    public let liabilityLiquidity: LiquidityTotals
    public let cardOverpayments: Money
    /// Balances posted directly to equity, including opening equity.
    public let postedEquity: Money
    public let priorEarnings: Money
    public let currentEarnings: Money
    public let equity: Money
}
