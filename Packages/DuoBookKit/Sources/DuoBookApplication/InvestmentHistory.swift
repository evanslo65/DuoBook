import FinancialCore
import Foundation
import LedgerDomain

struct InvestmentHistory {
    private struct Balance {
        var units: Int64 = 0
        var basis: Int64 = 0
        var realized: Int64 = 0
        var dividends: Int64 = 0
    }

    private static let scale: Int64 = 1_000_000
    private var balances: [UUID: Balance] = [:]
    private var last: AccountingDate?
    let plan: WorkspacePlanning
    let currency: Currency

    init(plan: WorkspacePlanning, currency: Currency) {
        self.plan = plan
        self.currency = currency
    }

    mutating func lines(_ activity: WorkspaceActivity) throws -> [ActivityJournal.Line]? {
        switch activity.event {
        case .buy(let holding, let shares, let gross, let fee, let cash):
            try advance(activity.date)
            let position = try definition(holding)
            try validate(gross)
            try validate(fee, zero: true)
            let cost = try gross.adding(fee)
            try acquire(holding, units: quantity(shares), basis: cost)
            return [.init(position.account, .debit, cost, flow: .investing), .init(cash, .credit, cost)]
        case .sell(let holding, let shares, let gross, let fees, let cash, let gainAccount):
            try advance(activity.date)
            let position = try definition(holding)
            try validate(gross)
            try validate(fees, zero: true)
            let proceeds = try gross.subtracting(fees)
            try validate(proceeds)
            let basis = try dispose(holding, units: quantity(shares))
            let gain = try proceeds.subtracting(basis)
            balances[holding, default: Balance()].realized = try money(balances[holding, default: Balance()].realized).adding(gain).minorUnits
            var lines: [ActivityJournal.Line] = [
                .init(cash, .debit, proceeds),
                .init(position.account, .credit, basis, flow: .investing),
            ]
            if gain.minorUnits < 0 {
                // The proceeds are the only cash receipt. Allocate them to the disposition.
                lines[1] = .init(position.account, .credit, basis,
                                 flow: PostingCashFlow(activity: .investing, cashMinorUnits: proceeds.minorUnits))
                lines.append(.init(gainAccount, .debit, try gain.negated(),
                                   flow: PostingCashFlow(activity: .investing, cashMinorUnits: 0)))
            } else if gain.minorUnits > 0 {
                lines.append(.init(gainAccount, .credit, gain, flow: .investing))
            }
            return lines
        case .split(let security, let numerator, let denominator):
            try advance(activity.date)
            guard (1...1_000_000).contains(numerator), (1...1_000_000).contains(denominator), numerator > denominator else {
                throw PlanningError.invalidAmount
            }
            let affected = plan.holdings.filter { $0.security.id == security && (balances[$0.id]?.units ?? 0) > 0 }
            guard !affected.isEmpty else { throw PlanningError.unknownRecord }
            for holding in affected {
                let units = balances[holding.id, default: Balance()].units
                let product = UInt64(units).multipliedFullWidth(by: UInt64(numerator))
                guard product.high < UInt64(denominator) else { throw MoneyError.overflow }
                let (quotient, remainder) = UInt64(denominator).dividingFullWidth(product)
                guard remainder == 0, let adjusted = Int64(exactly: quotient) else { throw PlanningError.invalidAmount }
                balances[holding.id, default: Balance()].units = adjusted
            }
            return nil
        case .transfer(let original, let destination, let shares):
            try advance(activity.date)
            let from = try definition(original), to = try definition(destination)
            guard original != destination, from.security == to.security else { throw PlanningError.invalidPlan }
            let units = try quantity(shares)
            let basis = try dispose(original, units: units)
            try acquire(destination, units: units, basis: basis)
            return [.init(to.account, .debit, basis), .init(from.account, .credit, basis)]
        case .dividend(let holding, let gross, let withholding, let cash, let income, let taxExpense):
            try advance(activity.date)
            _ = try definition(holding)
            try validate(gross)
            try validate(withholding, zero: true)
            let net = try gross.subtracting(withholding)
            try validate(net)
            balances[holding, default: Balance()].dividends = try money(balances[holding, default: Balance()].dividends).adding(net).minorUnits
            return [
                .init(cash, .debit, net),
                .init(taxExpense, .debit, withholding,
                      flow: PostingCashFlow(activity: .operating, cashMinorUnits: 0)),
                .init(income, .credit, gross, flow: PostingCashFlow(activity: .operating, cashMinorUnits: net.minorUnits)),
            ]
        default: return nil
        }
    }

    func positions(through day: AccountingDate) throws -> [InvestmentPosition] {
        try plan.holdings.map { holding in
            let balance = balances[holding.id, default: Balance()]
            let quantity = Decimal(balance.units) / Decimal(Self.scale)
            let basis = money(balance.basis)
            let quote = plan.quotes.filter { $0.security == holding.security.id && $0.date <= day }.max { $0.date < $1.date }
            let value = try quote.map { try Money(roundingMajorUnits: $0.price * quantity, currency: currency) }
            return try InvestmentPosition(holding: holding, quantity: quantity, basis: basis, realized: money(balance.realized),
                                          dividends: money(balance.dividends), marketValue: value,
                                          unrealized: value.map { try $0.subtracting(basis) }, quoteDate: quote?.date)
        }
    }

    private mutating func advance(_ date: AccountingDate) throws {
        guard last.map({ $0 <= date }) != false else { throw PlanningError.invalidChronology }
        last = date
    }

    private func definition(_ id: UUID) throws -> InvestmentHolding {
        guard let holding = plan.holdings.first(where: { $0.id == id }) else { throw PlanningError.unknownRecord }
        return holding
    }

    private func quantity(_ shares: Decimal) throws -> Int64 {
        var input = shares
        var scaled = Decimal()
        guard !shares.isNaN, shares > 0,
              NSDecimalMultiplyByPowerOf10(&scaled, &input, 6, .bankers) == .noError,
              scaled <= Decimal(Int64.max) else { throw PlanningError.invalidAmount }
        let units = NSDecimalNumber(decimal: scaled).int64Value
        guard units > 0, Decimal(units) == scaled else { throw PlanningError.invalidAmount }
        return units
    }

    private mutating func acquire(_ id: UUID, units: Int64, basis: Money) throws {
        var balance = balances[id, default: Balance()]
        let (sum, overflow) = balance.units.addingReportingOverflow(units)
        guard !overflow else { throw MoneyError.overflow }
        balance.units = sum
        balance.basis = try money(balance.basis).adding(basis).minorUnits
        balances[id] = balance
    }

    private mutating func dispose(_ id: UUID, units: Int64) throws -> Money {
        var balance = balances[id, default: Balance()]
        guard units <= balance.units else { throw PlanningError.insufficientHolding }
        let product = UInt64(balance.basis).multipliedFullWidth(by: UInt64(units))
        let divisor = UInt64(balance.units)
        let (whole, remainder) = divisor.dividingFullWidth(product)
        let extra: UInt64 = remainder * 2 > divisor || (remainder * 2 == divisor && whole % 2 == 1) ? 1 : 0
        let cost = Int64(whole + extra)
        guard cost > 0 else { throw PlanningError.invalidAmount }
        balance.basis -= cost
        balance.units -= units
        balances[id] = balance
        return money(cost)
    }

    private func money(_ units: Int64) -> Money { Money(minorUnits: units, currency: currency) }

    private func validate(_ money: Money, zero: Bool = false) throws {
        guard money.currency == currency, money.minorUnits >= (zero ? 0 : 1) else { throw PlanningError.invalidAmount }
    }
}

extension WorkspacePlanning {
    public func investments(through date: AccountingDate, currency: Currency) throws -> [InvestmentPosition] {
        var history = InvestmentHistory(plan: self, currency: currency)
        for activity in activities where activity.date <= date { _ = try history.lines(activity) }
        return try history.positions(through: date)
    }
}
