public enum MoneyError: Error, Equatable, Sendable {
    case currencyMismatch
    case overflow
    case invalidAmount
    case unsupportedPrecision
}
