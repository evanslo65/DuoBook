import FinancialCore

public struct TrialBalance: Sendable {
    public struct Row: Sendable {
        public let accountID: AccountID
        public let debit: Money
        public let credit: Money
    }

    public let through: AccountingDate
    public let rows: [Row]
    public let totalDebits: Money
    public let totalCredits: Money
}
