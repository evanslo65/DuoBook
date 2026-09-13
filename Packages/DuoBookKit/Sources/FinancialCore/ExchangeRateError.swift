public enum ExchangeRateError: Error, Equatable, Sendable {
    case invalidRate
    case calculationPrecision
}
