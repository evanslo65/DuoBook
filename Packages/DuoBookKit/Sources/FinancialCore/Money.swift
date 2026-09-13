import Foundation

/// A signed amount in the currency catalog's minor units.
public struct Money: Hashable, Codable, Sendable {
    public let minorUnits: Int64
    public let currency: Currency

    public init(minorUnits: Int64, currency: Currency) {
        self.minorUnits = minorUnits
        self.currency = currency
    }

    /// Rejects amounts that require rounding to fit the currency.
    public init(exactMajorUnits: Decimal, currency: Currency) throws {
        try self.init(majorUnits: exactMajorUnits, currency: currency, allowRounding: false)
    }

    /// Quantizes to the nearest minor unit, with ties going to the even unit.
    public init(roundingMajorUnits: Decimal, currency: Currency) throws {
        try self.init(majorUnits: roundingMajorUnits, currency: currency, allowRounding: true)
    }

    public var majorUnits: Decimal {
        Decimal(sign: .plus, exponent: -currency.minorUnitExponent, significand: Decimal(minorUnits))
    }

    public func adding(_ other: Self) throws -> Self {
        guard currency == other.currency else { throw MoneyError.currencyMismatch }
        let (sum, overflow) = minorUnits.addingReportingOverflow(other.minorUnits)
        guard !overflow else { throw MoneyError.overflow }
        return Self(minorUnits: sum, currency: currency)
    }

    public func subtracting(_ other: Self) throws -> Self {
        guard currency == other.currency else { throw MoneyError.currencyMismatch }
        let (difference, overflow) = minorUnits.subtractingReportingOverflow(other.minorUnits)
        guard !overflow else { throw MoneyError.overflow }
        return Self(minorUnits: difference, currency: currency)
    }

    public func negated() throws -> Self {
        try Self(minorUnits: 0, currency: currency).subtracting(self)
    }

    private init(majorUnits: Decimal, currency: Currency, allowRounding: Bool) throws {
        guard !majorUnits.isNaN else { throw MoneyError.invalidAmount }
        var amount = majorUnits
        var scaled = Decimal()
        switch NSDecimalMultiplyByPowerOf10(&scaled, &amount, Int16(currency.minorUnitExponent), .bankers) {
        case .noError: break
        case .overflow: throw MoneyError.overflow
        default: throw MoneyError.unsupportedPrecision
        }

        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .bankers)
        guard allowRounding || rounded == scaled else { throw MoneyError.unsupportedPrecision }
        guard rounded >= Decimal(Int64.min), rounded <= Decimal(Int64.max) else {
            throw MoneyError.overflow
        }
        self.init(minorUnits: NSDecimalNumber(decimal: rounded).int64Value, currency: currency)
    }
}
