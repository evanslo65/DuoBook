import FinancialCore

public enum InMemoryLedgerError: Error, Equatable, Sendable {
    case ledgerMismatch(expected: LedgerID, actual: LedgerID)
    case baseCurrencyMismatch(expected: Currency, actual: Currency)
    case operationConflict(OperationID)
    case activityBeforeOpening(effectiveDate: AccountingDate, openingDate: AccountingDate)
    case openingRequiresOpeningOperation
    case correctionRequiresCorrectionOperation
    case duplicateEntry(JournalEntryID)
    case duplicatePosting(PostingID)
    case balanceOverflow(AccountID)
}
