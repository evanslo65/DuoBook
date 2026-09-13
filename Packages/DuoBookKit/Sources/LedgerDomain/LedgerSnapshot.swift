import FinancialCore

public struct LedgerSnapshot: Equatable, Sendable {
    public let ledgerID: LedgerID
    public let baseCurrency: Currency
    public let revision: UInt64
    /// Cash at the opening boundary, before any ordinary activity.
    public let openingCash: Money
    /// Entries in application order.
    public let entries: [JournalEntry]

    public var activityEntries: [JournalEntry] {
        entries.filter { $0.kind != .opening }
    }

    /// Debit-positive balances for accounts touched by applied entries.
    public let debitPositiveBalances: [AccountID: Money]
}
