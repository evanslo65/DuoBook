import FinancialCore

/// A journal entry balanced in the book currency and validated against the account chart.
public struct JournalEntry: Hashable, Identifiable, Sendable {
    public let id: JournalEntryID
    public let kind: JournalEntryKind
    public let operationID: OperationID
    public let ledgerID: LedgerID
    public let effectiveDate: AccountingDate
    public let baseCurrency: Currency
    public let memo: String
    public let postings: [Posting]
    public let totalPerSide: Money
    public let foreignExchange: FXImpact?

    public init(
        id: JournalEntryID,
        operationID: OperationID,
        ledgerID: LedgerID,
        effectiveDate: AccountingDate,
        baseCurrency: Currency,
        memo: String = "",
        postings: [Posting],
        chart: ChartOfAccounts
    ) throws {
        try self.init(
            kind: .activity, id: id, operationID: operationID, ledgerID: ledgerID, effectiveDate: effectiveDate,
            baseCurrency: baseCurrency, memo: memo, postings: postings, chart: chart
        )
    }

    init(
        kind: JournalEntryKind,
        id: JournalEntryID,
        operationID: OperationID,
        ledgerID: LedgerID,
        effectiveDate: AccountingDate,
        baseCurrency: Currency,
        memo: String = "",
        postings: [Posting],
        chart: ChartOfAccounts,
        foreignExchange: FXImpact? = nil
    ) throws {
        guard Set(postings.lazy.map(\.accountID)).count >= 2 else {
            throw JournalEntryValidationError.tooFewDistinctAccounts
        }

        var postingIDs: Set<PostingID> = []
        var debitTotal = Money(minorUnits: 0, currency: baseCurrency)
        var creditTotal = debitTotal
        for posting in postings {
            guard posting.ledgerID == ledgerID else {
                throw JournalEntryValidationError.postingLedgerMismatch(
                    postingID: posting.id, expected: ledgerID, actual: posting.ledgerID
                )
            }
            guard posting.baseAmount.currency == baseCurrency else {
                throw JournalEntryValidationError.postingCurrencyMismatch(
                    postingID: posting.id, expected: baseCurrency, actual: posting.baseAmount.currency
                )
            }
            guard postingIDs.insert(posting.id).inserted else {
                throw JournalEntryValidationError.duplicatePosting(posting.id)
            }
            let account = try chart.postingAccount(posting.accountID, in: ledgerID)
            if (account.currency ?? baseCurrency) != baseCurrency, foreignExchange == nil {
                throw FXError.invalidAccounts
            }

            do {
                switch posting.side {
                case .debit:
                    debitTotal = try debitTotal.adding(posting.baseAmount)
                case .credit:
                    creditTotal = try creditTotal.adding(posting.baseAmount)
                }
            } catch MoneyError.overflow {
                throw JournalEntryValidationError.totalOverflow(side: posting.side)
            }
        }

        guard debitTotal == creditTotal else {
            throw JournalEntryValidationError.unbalanced(
                debitMinorUnits: debitTotal.minorUnits, creditMinorUnits: creditTotal.minorUnits
            )
        }

        self.id = id
        self.kind = kind
        self.operationID = operationID
        self.ledgerID = ledgerID
        self.effectiveDate = effectiveDate
        self.baseCurrency = baseCurrency
        self.memo = memo
        self.postings = postings
        self.totalPerSide = debitTotal
        self.foreignExchange = foreignExchange
    }
}
