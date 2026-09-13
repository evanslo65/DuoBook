public enum AccountingDateError: Error, Equatable, Sendable {
    case invalidDate
    case outOfRange
    case invalidPeriod
    case invalidFiscalMonth
}
