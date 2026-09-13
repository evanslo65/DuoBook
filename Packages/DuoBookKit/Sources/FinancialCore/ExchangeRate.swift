import Foundation

/// A rate quoted as destination major units per one source major unit.
public struct ExchangeRate: Hashable, Sendable {
    public let source: Currency
    public let destination: Currency
    public let destinationUnitsPerSourceUnit: Decimal

    public init(source: Currency, destination: Currency, destinationUnitsPerSourceUnit: Decimal) throws {
        guard !destinationUnitsPerSourceUnit.isNaN, destinationUnitsPerSourceUnit > 0 else {
            throw ExchangeRateError.invalidRate
        }
        self.source = source
        self.destination = destination
        self.destinationUnitsPerSourceUnit = destinationUnitsPerSourceUnit
    }

    public func convert(_ amount: Money) throws -> Money {
        guard amount.currency == source else { throw MoneyError.currencyMismatch }
        var majorUnits = amount.majorUnits
        var rate = destinationUnitsPerSourceUnit
        var converted = Decimal()
        switch NSDecimalMultiply(&converted, &majorUnits, &rate, .bankers) {
        case .noError:
            return try Money(roundingMajorUnits: converted, currency: destination)
        case .overflow:
            throw MoneyError.overflow
        default:
            throw ExchangeRateError.calculationPrecision
        }
    }
}
