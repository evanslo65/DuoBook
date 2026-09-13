import FinancialCore

/// Editable journal input scoped to a ledger. Actuals consume validated postings.
public struct JournalDraft: Hashable, Identifiable, Sendable {
    public let id: JournalDraftID
    public let ledgerID: LedgerID
    public var effectiveDate: AccountingDate?
    public var memo: String
    public var lines: [PostingDraft]

    public init(
        id: JournalDraftID,
        ledgerID: LedgerID,
        effectiveDate: AccountingDate? = nil,
        memo: String = "",
        lines: [PostingDraft] = []
    ) {
        self.id = id
        self.ledgerID = ledgerID
        self.effectiveDate = effectiveDate
        self.memo = memo
        self.lines = lines
    }
}
