import FinancialCore
import Foundation
import Testing

struct MoneyTests {
    @Test func signedArithmeticPreservesCurrency() throws {
        let amount = Money(minorUnits: 325, currency: .usd)
        let adjustment = Money(minorUnits: -450, currency: .usd)
        #expect(try amount.adding(adjustment) == Money(minorUnits: -125, currency: .usd))
        #expect(try amount.subtracting(adjustment) == Money(minorUnits: 775, currency: .usd))
        #expect(try adjustment.negated() == Money(minorUnits: 450, currency: .usd))
    }

    @Test func arithmeticRejectsMismatchAndOverflow() {
        let max = Money(minorUnits: .max, currency: .usd)
        let min = Money(minorUnits: .min, currency: .usd)
        let one = Money(minorUnits: 1, currency: .usd)
        let yen = Money(minorUnits: 1, currency: .jpy)
        #expect(throws: MoneyError.currencyMismatch) { try max.adding(yen) }
        #expect(throws: MoneyError.currencyMismatch) { try min.subtracting(yen) }
        #expect(throws: MoneyError.overflow) { try max.adding(one) }
        #expect(throws: MoneyError.overflow) { try min.subtracting(one) }
        #expect(throws: MoneyError.overflow) { try min.negated() }
    }

    @Test(arguments: Currency.allCases)
    func decimalRoundTripsAtBothLimits(currency: Currency) throws {
        for minorUnits in [Int64.min, -1, 0, 1, Int64.max] {
            let amount = Money(minorUnits: minorUnits, currency: currency)
            #expect(try Money(exactMajorUnits: amount.majorUnits, currency: currency) == amount)
        }
    }

    @Test func rejectsNonrepresentableAmounts() {
        #expect(throws: MoneyError.unsupportedPrecision) {
            try Money(exactMajorUnits: Decimal(1) / 1000, currency: .usd)
        }
        #expect(throws: MoneyError.overflow) {
            try Money(exactMajorUnits: Decimal(Int64.max) + 1, currency: .jpy)
        }
        #expect(throws: MoneyError.invalidAmount) {
            try Money(exactMajorUnits: .nan, currency: .jpy)
        }
    }

    @Test func decimalUnitsFollowCurrencyPrecision() throws {
        #expect(Money(minorUnits: 125, currency: .jpy).majorUnits == 125)
        #expect(Money(minorUnits: 125, currency: .usd).majorUnits == Decimal(125) / 100)
        #expect(Money(minorUnits: 125, currency: .kwd).majorUnits == Decimal(125) / 1000)
        let amount = Money(minorUnits: -125, currency: .kwd)
        let data = try JSONEncoder().encode(amount)
        #expect(try JSONDecoder().decode(Money.self, from: data) == amount)
    }
}
