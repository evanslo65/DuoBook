import FinancialCore
import Foundation
import Testing

struct RoundingTests {
    @Test func roundsSignedMidpointsToEven() throws {
        for (mills, cents) in [(1_005, 100), (1_015, 102), (-1_005, -100), (-1_015, -102), (1_006, 101)] {
            let money = try Money(roundingMajorUnits: Decimal(mills) / 1000, currency: .usd)
            #expect(money.minorUnits == Int64(cents))
        }
    }

    @Test func convertsInTheDeclaredDirectionAndRoundsOnlyAtDestination() throws {
        let rate = try ExchangeRate(source: .kwd, destination: .jpy, destinationUnitsPerSourceUnit: 500)
        let source = Money(minorUnits: 2_005, currency: .kwd)
        #expect(try rate.convert(source) == Money(minorUnits: 1_002, currency: .jpy))
        #expect(throws: MoneyError.currencyMismatch) {
            try rate.convert(Money(minorUnits: 2_005, currency: .jpy))
        }
    }

    @Test func rejectsInvalidRatesAndConversionOverflow() throws {
        for invalid in [Decimal.zero, -1, .nan] {
            #expect(throws: ExchangeRateError.invalidRate) {
                try ExchangeRate(source: .usd, destination: .twd, destinationUnitsPerSourceUnit: invalid)
            }
        }
        let rate = try ExchangeRate(source: .usd, destination: .twd, destinationUnitsPerSourceUnit: 2)
        #expect(throws: MoneyError.overflow) {
            try rate.convert(Money(minorUnits: .max, currency: .usd))
        }
    }

    @Test func allocationConservesUnitsAndBreaksTiesInInputOrder() throws {
        #expect(try MinorUnitAllocation.allocate(10_000, weights: [1, 1, 1]) == [3_334, 3_333, 3_333])
        #expect(try MinorUnitAllocation.allocate(2, weights: [0, 1, 2, 3]) == [0, 0, 1, 1])
        #expect(try MinorUnitAllocation.allocate(0, weights: [1, 0]) == [0, 0])
        let largeWeight = UInt64(Int64.max - 1)
        #expect(try MinorUnitAllocation.allocate(.max, weights: [largeWeight, 1]) == [.max - 1, 1])
    }

    @Test func rejectsInvalidAllocationInputs() {
        #expect(throws: AllocationError.negativeAmount) { try MinorUnitAllocation.allocate(-1, weights: [1]) }
        #expect(throws: AllocationError.zeroTotalWeight) { try MinorUnitAllocation.allocate(10, weights: []) }
        #expect(throws: AllocationError.zeroTotalWeight) { try MinorUnitAllocation.allocate(0, weights: [0, 0]) }
        #expect(throws: AllocationError.weightOverflow) { try MinorUnitAllocation.allocate(10, weights: [.max, 1]) }
    }
}
