import FinancialCore
import Foundation

public struct LoanInstallment: Identifiable, Sendable {
    public var id: AccountingDate { date }
    public let date: AccountingDate
    public let principal: Money
    public let interest: Money
    public let remaining: Money
}

extension LoanPlan {
    public func schedule(outstanding: Money? = nil, startingAt date: AccountingDate? = nil) throws -> [LoanInstallment] {
        guard (1...600).contains(installments), amount.minorUnits > 0,
              !annualRate.isNaN, (0...1).contains(annualRate) else { throw PlanningError.invalidPlan }
        var balance = outstanding ?? amount
        guard balance.currency == amount.currency, balance.minorUnits >= 0 else { throw PlanningError.invalidAmount }
        let rate = annualRate / 12
        let discount = 1 / (1 + rate)
        var present = Decimal(0)
        var factor = Decimal(1)
        for _ in 0..<installments {
            factor *= discount
            present += factor
        }
        let payment = try Money(roundingMajorUnits: amount.majorUnits / present, currency: amount.currency)
        let minimum = Money(minorUnits: 1, currency: amount.currency)
        var schedule: [LoanInstallment] = []
        var offset = 0
        if let date, date > firstDue {
            offset = max(0, (date.year - firstDue.year) * 12 + date.month - firstDue.month)
            if try firstDue.monthOffset(offset) < date { offset += 1 }
        }
        let startOffset = offset
        let finalOffset = max(offset, installments - 1)
        while balance.minorUnits > 0 && offset <= finalOffset && offset - startOffset < 600 {
            let interest = try Money(roundingMajorUnits: balance.majorUnits * rate, currency: amount.currency)
            let regular = try payment.subtracting(interest)
            let principal = offset == finalOffset ? balance :
                Money(minorUnits: min(balance.minorUnits, max(minimum.minorUnits, regular.minorUnits)), currency: amount.currency)
            balance = try balance.subtracting(principal)
            schedule.append(try LoanInstallment(date: firstDue.monthOffset(offset), principal: principal,
                                               interest: interest, remaining: balance))
            offset += 1
        }
        return schedule
    }
}
