import FinancialCore

/// A request to reverse a committed entry, optionally replacing it in the same operation.
public struct JournalCorrection: Equatable, Sendable {
    public let originalEntryID: JournalEntryID
    public let reversalEntryID: JournalEntryID
    public let operationID: OperationID
    public let effectiveDate: AccountingDate
    public let reversalPostingIDs: [PostingID]
    public let replacement: JournalEntry?

    public init(
        originalEntryID: JournalEntryID,
        reversalEntryID: JournalEntryID,
        operationID: OperationID,
        effectiveDate: AccountingDate,
        reversalPostingIDs: [PostingID],
        replacement: JournalEntry? = nil
    ) {
        self.originalEntryID = originalEntryID
        self.reversalEntryID = reversalEntryID
        self.operationID = operationID
        self.effectiveDate = effectiveDate
        self.reversalPostingIDs = reversalPostingIDs
        self.replacement = replacement
    }

    func makeReversal(of original: JournalEntry, chart: ChartOfAccounts) throws -> JournalEntry {
        guard effectiveDate >= original.effectiveDate else {
            throw JournalCorrectionError.reversalBeforeOriginal(original.id)
        }
        guard reversalPostingIDs.count == original.postings.count else {
            throw JournalCorrectionError.reversalPostingCountMismatch(
                expected: original.postings.count, actual: reversalPostingIDs.count
            )
        }
        let postings = try zip(reversalPostingIDs, original.postings).map { id, posting in
            try Posting(
                id: id, ledgerID: original.ledgerID, accountID: posting.accountID, side: posting.side.opposite,
                originalAmount: posting.originalAmount, baseAmount: posting.baseAmount,
                ledgerCurrency: original.baseCurrency, chart: chart, cashFlow: posting.cashFlow,
                permitsForeign: original.foreignExchange != nil
            )
        }
        return try JournalEntry(
            kind: .reversal(of: original.id), id: reversalEntryID, operationID: operationID,
            ledgerID: original.ledgerID, effectiveDate: effectiveDate,
            baseCurrency: original.baseCurrency, postings: postings, chart: chart,
            foreignExchange: original.foreignExchange?.reversed()
        )
    }
}
