import FinancialCore
import LedgerDomain

public struct CashFlowStatement: Sendable {
    public struct Section: Sendable {
        public let receipts: Money
        /// Payments are shown as a positive amount.
        public let payments: Money
        public let net: Money

        init(receipts: Money, payments: Money) throws {
            self.receipts = receipts
            self.payments = payments
            self.net = try receipts.subtracting(payments)
        }
    }

    public struct NoncashActivity: Sendable {
        public let entryID: JournalEntryID
        public let postingID: PostingID
        public let activity: CashFlowActivity
        public let side: PostingSide
        public let amount: Money
    }

    public let period: AccountingPeriod
    public let beginningCash: Money
    public let operating: Section
    public let investing: Section
    public let financing: Section
    public let currencyEffect: Money
    public let netChange: Money
    public let endingCash: Money
    /// Noncash investing and financing portions, shown by posting for traceability.
    public let noncashActivities: [NoncashActivity]
}
