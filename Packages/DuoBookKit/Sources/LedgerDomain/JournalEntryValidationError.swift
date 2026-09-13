import FinancialCore

public enum JournalEntryValidationError: Error, Equatable, Sendable {
    case tooFewDistinctAccounts
    case duplicatePosting(PostingID)
    case postingLedgerMismatch(postingID: PostingID, expected: LedgerID, actual: LedgerID)
    case postingCurrencyMismatch(postingID: PostingID, expected: Currency, actual: Currency)
    case totalOverflow(side: PostingSide)
    case unbalanced(debitMinorUnits: Int64, creditMinorUnits: Int64)
}
