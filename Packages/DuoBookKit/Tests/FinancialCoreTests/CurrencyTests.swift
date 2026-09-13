import FinancialCore
import Testing

struct CurrencyTests {
    @Test(arguments: [
        ("JPY", 0), ("USD", 2), ("TWD", 2),
        ("EUR", 2), ("GBP", 2), ("KWD", 3)
    ])
    func storagePrecision(code: String, exponent: Int) throws {
        let currency = try #require(Currency(rawValue: code))
        #expect(currency.rawValue == code)
        #expect(currency.minorUnitExponent == exponent)
    }

    @Test func unknownCodeHasNoAssumedPrecision() {
        #expect(Currency(rawValue: "INVALID") == nil)
    }
}
