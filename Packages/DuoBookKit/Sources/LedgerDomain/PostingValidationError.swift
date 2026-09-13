import FinancialCore

public enum PostingValidationError: Error, Equatable, Sendable {
    case invalidSide(String)
    case cashFlowOnCashAccount
    case invalidCashAllocation
    case nonpositiveOriginalAmount
    case nonpositiveBaseAmount
    case originalCurrencyMismatch(expected: Currency, actual: Currency)
    case baseCurrencyMismatch(expected: Currency, actual: Currency)
    case sameCurrencyAmountMismatch(original: Int64, base: Int64)
}
