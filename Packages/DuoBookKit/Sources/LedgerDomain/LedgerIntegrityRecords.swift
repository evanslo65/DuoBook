import FinancialCore

/// Unvalidated ledger records in application order, with lines in posting order for each entry.
public struct LedgerIntegrityRecords: Sendable {
    public struct Entry: Sendable {
        public let id: JournalEntryID
        public let kind: JournalEntryKind
        public let operationID: OperationID
        public let ledgerID: LedgerID
        public let effectiveDate: AccountingDate
        public let baseCurrency: Currency
        public let foreignExchange: FXImpact?

        public init(
            id: JournalEntryID, kind: JournalEntryKind, operationID: OperationID, ledgerID: LedgerID,
            effectiveDate: AccountingDate, baseCurrency: Currency, foreignExchange: FXImpact? = nil
        ) {
            self.id = id
            self.kind = kind
            self.operationID = operationID
            self.ledgerID = ledgerID
            self.effectiveDate = effectiveDate
            self.baseCurrency = baseCurrency
            self.foreignExchange = foreignExchange
        }
    }

    public struct Line: Sendable {
        public let id: PostingID
        public let entryID: JournalEntryID
        public let ledgerID: LedgerID
        public let accountID: AccountID
        public let side: String
        public let originalAmount: Money
        public let baseAmount: Money
        public let cashFlow: PostingCashFlow?

        public init(
            id: PostingID, entryID: JournalEntryID, ledgerID: LedgerID, accountID: AccountID, side: String,
            originalAmount: Money, baseAmount: Money, cashFlow: PostingCashFlow? = nil
        ) {
            self.id = id
            self.entryID = entryID
            self.ledgerID = ledgerID
            self.accountID = accountID
            self.side = side
            self.originalAmount = originalAmount
            self.baseAmount = baseAmount
            self.cashFlow = cashFlow
        }
    }

    public let ledgerID: LedgerID
    public let baseCurrency: Currency
    public let revision: UInt64
    public let openingCash: Money
    public let accounts: [LedgerAccount]
    public let entries: [Entry]
    public let lines: [Line]
    public let debitPositiveBalances: [AccountID: Money]

    public init(
        ledgerID: LedgerID, baseCurrency: Currency, revision: UInt64, openingCash: Money,
        accounts: [LedgerAccount], entries: [Entry], lines: [Line], debitPositiveBalances: [AccountID: Money]
    ) {
        self.ledgerID = ledgerID
        self.baseCurrency = baseCurrency
        self.revision = revision
        self.openingCash = openingCash
        self.accounts = accounts
        self.entries = entries
        self.lines = lines
        self.debitPositiveBalances = debitPositiveBalances
    }

    init(snapshot: LedgerSnapshot, accounts: [LedgerAccount]) {
        self.init(
            ledgerID: snapshot.ledgerID, baseCurrency: snapshot.baseCurrency, revision: snapshot.revision,
            openingCash: snapshot.openingCash, accounts: accounts,
            entries: snapshot.entries.map { entry in
                Entry(
                    id: entry.id, kind: entry.kind, operationID: entry.operationID, ledgerID: entry.ledgerID,
                    effectiveDate: entry.effectiveDate, baseCurrency: entry.baseCurrency, foreignExchange: entry.foreignExchange
                )
            },
            lines: snapshot.entries.flatMap { entry in
                entry.postings.map { posting in
                    Line(
                        id: posting.id, entryID: entry.id, ledgerID: posting.ledgerID, accountID: posting.accountID,
                        side: posting.side.rawValue, originalAmount: posting.originalAmount, baseAmount: posting.baseAmount,
                        cashFlow: posting.cashFlow
                    )
                }
            },
            debitPositiveBalances: snapshot.debitPositiveBalances
        )
    }
}
