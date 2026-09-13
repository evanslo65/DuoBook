import FinancialCore

public enum AccountValidationError: Error, Equatable, Sendable {
    case accountLedgerMismatch(accountID: AccountID, expected: LedgerID, actual: LedgerID)
    case duplicateAccount(AccountID)
    case invalidCashAccount(AccountID)
    case missingParent(accountID: AccountID, parentID: AccountID)
    case hierarchyCycle(AccountID)
    case postingLedgerMismatch(expected: LedgerID, actual: LedgerID)
    case accountNotFound(AccountID)
    case groupAccountCannotReceivePostings(AccountID)
}
