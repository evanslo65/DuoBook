import FinancialCore
import LedgerDomain

public struct AccountLedger: Sendable {
    public struct Line: Sendable {
        public let entryID: JournalEntryID
        public let effectiveDate: AccountingDate
        public let posting: Posting
        /// Unavailable when an intermediate line balance exceeds the money range.
        public let runningBalance: Money?
    }

    public let accountID: AccountID
    public let period: AccountingPeriod
    public let beginningBalance: Money
    public let endingBalance: Money
    public let lines: [Line]
}
