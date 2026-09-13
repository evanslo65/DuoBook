import FinancialCore
import Foundation
import Testing

struct AccountingDateTests {
    @Test func validatesGregorianDatesIncludingLeapCenturies() throws {
        #expect(try AccountingDate(key: 20_000_229).successor().key == 20_000_301)
        #expect(try AccountingDate(key: 20_241_231).successor().key == 20_250_101)
        for invalid in [-1, 101, 19_000_229, 20_230_229, 20_241_301, 20_240_431, 20_240_100] {
            #expect(throws: AccountingDateError.invalidDate) { try AccountingDate(key: invalid) }
        }
        #expect(throws: AccountingDateError.outOfRange) {
            try AccountingDate(key: 99_991_231).successor()
        }
    }

    @Test func persistedKeyIsValidatedDuringDecoding() throws {
        let date = try AccountingDate(year: 2024, month: 2, day: 29)
        #expect(try JSONEncoder().encode(date) == Data("20240229".utf8))
        #expect(try JSONDecoder().decode(AccountingDate.self, from: Data("20240229".utf8)) == date)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(AccountingDate.self, from: Data("20240230".utf8))
        }
    }

    @Test func sameInstantUsesTheExplicitLedgerTimeZone() throws {
        let instant = try Date("2024-03-01T00:30:00Z", strategy: .iso8601)
        let taipei = try #require(TimeZone(identifier: "Asia/Taipei"))
        let losAngeles = try #require(TimeZone(identifier: "America/Los_Angeles"))
        #expect(try AccountingDate(instant: instant, ledgerTimeZone: taipei).key == 20_240_301)
        #expect(try AccountingDate(instant: instant, ledgerTimeZone: losAngeles).key == 20_240_229)
    }

    @Test func instantConversionUsesTheSameGregorianCalendarBefore1582() throws {
        let instant = Date(timeIntervalSince1970: -12_219_336_000)
        let date = try AccountingDate(instant: instant, ledgerTimeZone: .gmt)
        #expect(date.key == 15_821_014)
        #expect(try date.successor().key == 15_821_015)
    }

    @Test func fiscalPeriodsUseInclusiveBoundsAcrossLeapDayAndYearBoundary() throws {
        let leapDay = try AccountingDate(key: 20_240_229)
        let period = try AccountingPeriod.fiscalYear(containing: leapDay, startingMonth: 3)
        #expect(period.start.key == 20_230_301)
        #expect(period.end.key == 20_240_229)
        #expect(period.contains(period.start))
        #expect(period.contains(leapDay))
        #expect(!(try period.contains(leapDay.successor())))
        let january = try AccountingPeriod.fiscalYear(containing: leapDay)
        #expect(january.start.key == 20_240_101)
        #expect(january.end.key == 20_241_231)
        #expect(throws: AccountingDateError.invalidPeriod) { try AccountingPeriod(start: leapDay, end: period.start) }
        #expect(throws: AccountingDateError.invalidFiscalMonth) {
            try AccountingPeriod.fiscalYear(containing: leapDay, startingMonth: 13)
        }
    }
}
