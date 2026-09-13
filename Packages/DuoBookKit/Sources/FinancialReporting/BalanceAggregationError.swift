import FinancialCore
import LedgerDomain

public enum BalanceAggregationError: Error, Equatable, Sendable {
    case ledgerMismatch(expected: LedgerID, actual: LedgerID)
    case accumulationOverflow
    case accountOverflow(AccountID)
    case typeOverflow(AccountType)
}
