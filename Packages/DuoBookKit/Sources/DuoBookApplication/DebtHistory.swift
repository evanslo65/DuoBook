import FinancialCore
import Foundation
import LedgerDomain

struct DebtHistory {
    private struct CardBalance {
        var operating: Int64 = 0
        var investing: Int64 = 0
    }

    private struct Charge {
        let card: AccountID
        let target: AccountID
        let original: Money
        let investing: Bool
        var refunded: Int64 = 0
    }

    let plan: WorkspacePlanning
    let journal: ActivityJournal
    private var charges: [UUID: Charge] = [:]
    private var cardBalances: [AccountID: CardBalance] = [:]
    private var loanBalances: [UUID: Money] = [:]
    private var lastDate: [AccountID: AccountingDate] = [:]

    init(plan: WorkspacePlanning, journal: ActivityJournal) {
        self.plan = plan
        self.journal = journal
    }

    mutating func lines(_ activity: WorkspaceActivity) throws -> [ActivityJournal.Line]? {
        switch activity.event {
        case .cardCharge(let card, let target, let amount):
            try advance(card, date: activity.date)
            try requireCard(card)
            try journal.valid(amount)
            let purchase = try journal.account(target)
            guard !purchase.isCash, [.expense, .asset].contains(purchase.classification.type) else { throw PlanningError.invalidAccount }
            let investing = purchase.classification.type == .asset
            try moveCard(card, amount: amount, investing: investing)
            charges[activity.id] = Charge(card: card, target: target, original: amount, investing: investing)
            return [.init(target, .debit, amount), .init(card, .credit, amount)]
        case .cardRefund(let originalID, let amount):
            guard var charge = charges[originalID] else { throw PlanningError.unknownRecord }
            try advance(charge.card, date: activity.date)
            try journal.valid(amount)
            guard amount.minorUnits <= charge.original.minorUnits - charge.refunded else { throw PlanningError.invalidAmount }
            charge.refunded += amount.minorUnits
            charges[originalID] = charge
            try moveCard(charge.card, amount: amount.negated(), investing: charge.investing)
            return [.init(charge.card, .debit, amount), .init(charge.target, .credit, amount)]
        case .cardPayment(let card, let cash, let amount, let allocation):
            try advance(card, date: activity.date)
            try requireCard(card)
            _ = try journal.account(cash, cash: true)
            try journal.valid(amount)
            let available = cardBalances[card, default: CardBalance()]
            let operating = max(0, available.operating)
            let investing = max(0, available.investing)
            let eligible = UInt64(operating) + UInt64(investing)
            let investingAmount: Money
            if let allocation {
                try journal.valid(allocation, zero: true)
                guard allocation.minorUnits <= min(amount.minorUnits, investing) else { throw PlanningError.invalidAmount }
                investingAmount = allocation
            } else if eligible == 0 {
                investingAmount = journal.zero
            } else {
                let distributable = Int64(min(UInt64(amount.minorUnits), eligible))
                let shares = try MinorUnitAllocation.allocate(distributable, weights: [UInt64(operating), UInt64(investing)])
                investingAmount = money(shares[1])
            }
            let operatingAmount = try amount.subtracting(investingAmount)
            try moveCard(card, amount: operatingAmount.negated(), investing: false)
            try moveCard(card, amount: investingAmount.negated(), investing: true)
            return [.init(card, .debit, operatingAmount, flow: .operating),
                    .init(card, .debit, investingAmount, flow: .investing),
                    .init(cash, .credit, amount)]
        case .loanDraw(let id, let cash):
            let loan = try requireLoan(id)
            try advance(loan.account, date: activity.date)
            guard loanBalances[id] == nil, activity.date <= loan.firstDue else { throw PlanningError.invalidChronology }
            _ = try journal.account(cash, cash: true)
            loanBalances[id] = loan.amount
            return [.init(cash, .debit, loan.amount), .init(loan.account, .credit, loan.amount, flow: .financing)]
        case .loanPayment(let id, let cash, let expense, let principal, let interest, let penalty):
            let loan = try requireLoan(id)
            try advance(loan.account, date: activity.date)
            _ = try journal.account(cash, cash: true)
            _ = try journal.account(expense, type: .expense)
            try journal.valid(principal, zero: true)
            try journal.valid(interest, zero: true)
            try journal.valid(penalty, zero: true)
            guard let outstanding = loanBalances[id], principal.minorUnits <= outstanding.minorUnits else {
                throw PlanningError.insufficientHolding
            }
            let total = try principal.adding(interest).adding(penalty)
            try journal.valid(total)
            loanBalances[id] = try outstanding.subtracting(principal)
            return [.init(loan.account, .debit, principal, flow: .financing), .init(expense, .debit, interest, flow: .operating),
                    .init(expense, .debit, penalty, flow: .operating), .init(cash, .credit, total)]
        default: return nil
        }
    }

    private func requireCard(_ account: AccountID) throws {
        guard plan.cards.contains(where: { $0.account == account }) else { throw PlanningError.unknownRecord }
    }

    private func requireLoan(_ id: UUID) throws -> LoanPlan {
        guard let loan = plan.loans.first(where: { $0.id == id }) else { throw PlanningError.unknownRecord }
        return loan
    }

    private mutating func advance(_ account: AccountID, date: AccountingDate) throws {
        guard lastDate[account].map({ $0 <= date }) != false else { throw PlanningError.invalidChronology }
        lastDate[account] = date
    }

    private mutating func moveCard(_ account: AccountID, amount: Money, investing: Bool) throws {
        let key = investing ? \CardBalance.investing : \CardBalance.operating
        let existing = cardBalances[account, default: CardBalance()][keyPath: key]
        cardBalances[account, default: CardBalance()][keyPath: key] = try money(existing).adding(amount).minorUnits
    }

    private func money(_ units: Int64) -> Money { Money(minorUnits: units, currency: journal.currency) }
}
