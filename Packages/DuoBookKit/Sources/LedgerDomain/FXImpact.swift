import FinancialCore

/// Keeps transaction-rate cash flows separate from cash movements measured at historical carrying cost.
public struct FXImpact: Hashable, Sendable {
    public let transaction: FXTransaction
    public let realized: Money
    public let operating: Money
    public let financing: Money

    func reversed() throws -> Self {
        try Self(transaction: transaction, realized: realized.negated(),
                 operating: operating.negated(), financing: financing.negated())
    }
}
