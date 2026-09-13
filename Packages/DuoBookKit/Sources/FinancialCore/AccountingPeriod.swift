/// An inclusive interval of accounting days.
public struct AccountingPeriod: Codable, Hashable, Sendable {
    private enum CodingKeys: String, CodingKey { case start, end }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(start: container.decode(AccountingDate.self, forKey: .start),
                      end: container.decode(AccountingDate.self, forKey: .end))
    }

    public let start: AccountingDate
    public let end: AccountingDate

    public init(start: AccountingDate, end: AccountingDate) throws {
        guard start <= end else { throw AccountingDateError.invalidPeriod }
        self.start = start
        self.end = end
    }

    public func contains(_ date: AccountingDate) -> Bool {
        start <= date && date <= end
    }

    public static func fiscalYear(containing date: AccountingDate, startingMonth: Int = 1) throws -> Self {
        guard (1...12).contains(startingMonth) else { throw AccountingDateError.invalidFiscalMonth }
        let startYear = date.month < startingMonth ? date.year - 1 : date.year
        let endYear = startingMonth == 1 ? startYear : startYear + 1
        let endMonth = startingMonth == 1 ? 12 : startingMonth - 1
        guard startYear >= 1, endYear <= 9999 else { throw AccountingDateError.outOfRange }
        let start = try AccountingDate(year: startYear, month: startingMonth, day: 1)
        let end = try AccountingDate(year: endYear, month: endMonth, day: AccountingDate.days(in: endMonth, year: endYear))
        return try Self(start: start, end: end)
    }
}
