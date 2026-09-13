import Foundation

/// A Gregorian ledger day, independent of device time zone and audit timestamps.
public struct AccountingDate: Hashable, Comparable, Codable, Sendable {
    public let key: Int
    public var year: Int { key / 10_000 }
    public var month: Int { key / 100 % 100 }
    public var day: Int { key % 100 }

    public init(year: Int, month: Int, day: Int) throws {
        guard (1...9999).contains(year), (1...12).contains(month),
              (1...Self.days(in: month, year: year)).contains(day) else {
            throw AccountingDateError.invalidDate
        }
        key = year * 10_000 + month * 100 + day
    }

    public init(key: Int) throws {
        try self.init(year: key / 10_000, month: key / 100 % 100, day: key % 100)
    }

    public init(instant: Date, ledgerTimeZone: TimeZone) throws {
        let secondsPerDay: TimeInterval = 86_400
        let secondsFrom2000 = instant.timeIntervalSince1970 - 946_684_800
        guard abs(secondsFrom2000) < 10_000 * 366 * secondsPerDay else {
            throw AccountingDateError.outOfRange
        }
        let localSeconds = secondsFrom2000 + TimeInterval(ledgerTimeZone.secondsFromGMT(for: instant))
        // Shift into 2000–2399 to avoid Foundation's Julian-to-Gregorian cutover.
        // The proleptic Gregorian calendar repeats every 400 years.
        let secondsPerCycle = 146_097 * secondsPerDay
        let cycles = (localSeconds / secondsPerCycle).rounded(.down)
        let shifted = Date(timeIntervalSince1970: 946_684_800 + (localSeconds - cycles * secondsPerCycle))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let date = calendar.dateComponents([.year, .month, .day], from: shifted)
        guard let cycleYear = date.year, let month = date.month, let day = date.day else {
            throw AccountingDateError.outOfRange
        }
        let year = cycleYear + 400 * Int(cycles)
        guard (1...9999).contains(year) else { throw AccountingDateError.outOfRange }
        try self.init(year: year, month: month, day: day)
    }

    public func successor() throws -> Self {
        if day < Self.days(in: month, year: year) {
            return try Self(year: year, month: month, day: day + 1)
        }
        if month < 12 {
            return try Self(year: year, month: month + 1, day: 1)
        }
        guard year < 9999 else { throw AccountingDateError.outOfRange }
        return try Self(year: year + 1, month: 1, day: 1)
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.key < rhs.key
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let key = try container.decode(Int.self)
        do {
            try self.init(key: key)
        } catch {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid Gregorian day key")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(key)
    }

    static func days(in month: Int, year: Int) -> Int {
        switch month {
        case 2: year.isMultiple(of: 4) && (!year.isMultiple(of: 100) || year.isMultiple(of: 400)) ? 29 : 28
        case 4, 6, 9, 11: 30
        default: 31
        }
    }
}
