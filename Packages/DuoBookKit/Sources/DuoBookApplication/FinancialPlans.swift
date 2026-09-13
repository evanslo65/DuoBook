import FinancialCore
import Foundation

public struct SavingsGoal: Equatable, Codable, Identifiable, Sendable {
    public let id: UUID
    public let name: String
    public let target: Money
    public let due: AccountingDate
    public let account: AccountID
    public let allocation: Money

    public init(id: UUID = UUID(), name: String, target: Money, due: AccountingDate, account: AccountID, allocation: Money) {
        self.id = id
        self.name = name
        self.target = target
        self.due = due
        self.account = account
        self.allocation = allocation
    }

    public func monthlyContribution(asOf date: AccountingDate) throws -> Money? {
        let remaining = max(0, try target.subtracting(allocation).minorUnits)
        if remaining == 0 { return Money(minorUnits: 0, currency: target.currency) }
        guard date < due else { return nil }
        let difference = (due.year - date.year) * 12 + due.month - date.month
        let months = Int64(max(1, difference + (due.day > date.day ? 1 : 0)))
        return Money(minorUnits: (remaining / months) + (remaining % months == 0 ? 0 : 1), currency: target.currency)
    }
}

public struct SpendingBudget: Equatable, Codable, Identifiable, Sendable {
    public let id: UUID
    public let account: AccountID
    public let limit: Money
    public let period: AccountingPeriod

    public init(id: UUID = UUID(), account: AccountID, limit: Money, period: AccountingPeriod) {
        self.id = id
        self.account = account
        self.limit = limit
        self.period = period
    }
}

public struct CardPlan: Equatable, Codable, Identifiable, Sendable {
    public var id: AccountID { account }
    public let account: AccountID
    public let limit: Money
    public let statementThrough: AccountingDate
    public let due: AccountingDate
    public let minimum: Money

    public init(account: AccountID, limit: Money, statementThrough: AccountingDate, due: AccountingDate, minimum: Money) {
        self.account = account
        self.limit = limit
        self.statementThrough = statementThrough
        self.due = due
        self.minimum = minimum
    }
}

public struct LoanPlan: Equatable, Codable, Identifiable, Sendable {
    public let id: UUID
    public let account: AccountID
    public let amount: Money
    public let annualRate: Decimal
    public let firstDue: AccountingDate
    public let installments: Int

    public init(id: UUID = UUID(), account: AccountID, amount: Money, annualRate: Decimal, firstDue: AccountingDate, installments: Int) {
        self.id = id
        self.account = account
        self.amount = amount
        self.annualRate = annualRate
        self.firstDue = firstDue
        self.installments = installments
    }
}

public struct RecurringTransaction: Equatable, Codable, Identifiable, Sendable {
    public enum Frequency: String, Codable, CaseIterable, Sendable { case monthly, annually }

    public let id: UUID
    public let name: String
    public let start: AccountingDate
    public let frequency: Frequency
    public let debit: AccountID
    public let credit: AccountID
    public let amount: Money

    public init(id: UUID = UUID(), name: String, start: AccountingDate, frequency: Frequency,
                debit: AccountID, credit: AccountID, amount: Money) {
        self.id = id
        self.name = name
        self.start = start
        self.frequency = frequency
        self.debit = debit
        self.credit = credit
        self.amount = amount
    }

    public func occurrences(from first: AccountingDate, through last: AccountingDate) throws -> [AccountingDate] {
        let strideInMonths = frequency == .monthly ? 1 : 12
        let startMonth = first >= start ? (first.year - start.year) * 12 + first.month - start.month : 0
        let lastMonth = (last.year - start.year) * 12 + last.month - start.month
        let offset = (startMonth / strideInMonths) * strideInMonths
        guard first <= last, offset <= lastMonth else { return [] }
        return try stride(from: offset, through: lastMonth, by: strideInMonths).compactMap { month in
            let day = try start.monthOffset(month)
            return day >= first && day <= last ? day : nil
        }
    }
}

extension AccountingDate {
    package func monthOffset(_ months: Int) throws -> Self {
        let (shifted, overflow) = (year * 12 + month - 1).addingReportingOverflow(months)
        guard !overflow, shifted >= 12, shifted < 120_000 else { throw AccountingDateError.outOfRange }
        let nextYear = shifted / 12
        let nextMonth = shifted % 12 + 1
        let leap = nextYear % 4 == 0 && (nextYear % 100 != 0 || nextYear % 400 == 0)
        let days = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        return try Self(year: nextYear, month: nextMonth, day: min(day, days[nextMonth - 1]))
    }
}
