import FinancialCore

public enum LedgerIntegrityError: Error, Equatable, Sendable {
    case duplicateEntry(JournalEntryID)
    case duplicatePosting(PostingID)
    case duplicateOperation(OperationID)
    case orphanPosting(postingID: PostingID, entryID: JournalEntryID)
    case entryLedgerMismatch(JournalEntryID)
    case entryCurrencyMismatch(JournalEntryID)
    case postingLedgerMismatch(PostingID)
    case invalidPosting(PostingID, PostingValidationError)
    case invalidEntry(JournalEntryID, JournalEntryValidationError)
    case invalidCorrectionLink(entryID: JournalEntryID, originalID: JournalEntryID)
    case duplicateReversal(JournalEntryID)
    case reversalPostingMismatch(JournalEntryID)
    case invalidOpening(JournalEntryID)
    case activityBeforeOpening(JournalEntryID)
    case revisionMismatch(expected: UInt64, actual: UInt64)
    case openingCashMismatch(expected: Money, actual: Money)
    case balanceOverflow(AccountID)
    case balanceMismatch(accountID: AccountID, expected: Money?, actual: Money?)
}
