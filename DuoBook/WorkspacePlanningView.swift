import DuoBookApplication
import FinancialCore
import FinancialReporting
import LedgerDomain
import SwiftUI

struct WorkspacePlanningView: View {
    let model: LedgerWorkspaceModel

    var body: some View {
        List {
            Section("Plan and track") {
                NavigationLink("Stocks and ETFs") { WorkspaceInvestments(model: model) }
                NavigationLink("Cards and Loans") { WorkspaceDebts(model: model) }
                NavigationLink("Budgets") { WorkspacePlans(model: model, kind: .budget) }
                NavigationLink("Goals") { WorkspacePlans(model: model, kind: .goal) }
                NavigationLink("Recurring Transactions") { WorkspacePlans(model: model, kind: .recurring) }
            }
            if let today = try? WorkspaceDates.day(.now), let horizon = try? WorkspacePlanDates.nextMonth(after: today) {
                Section("Upcoming payments") {
                    let due = upcoming(from: today, through: horizon)
                    if due.isEmpty {
                        Text("No planned payments in the next month.")
                    } else {
                        ForEach(due) { payment in
                            VStack(alignment: .leading) {
                                MoneyRow(payment.name, payment.amount)
                                Text(WorkspaceDates.label(payment.date)).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Planning")
    }

    private func upcoming(from today: AccountingDate, through last: AccountingDate) -> [UpcomingPayment] {
        var due = model.planning.cards.compactMap { card -> UpcomingPayment? in
            guard card.due <= last, card.minimum.minorUnits > 0,
                  let balance = try? model.planningBalance(card.account, through: today), balance.minorUnits > 0 else { return nil }
            return UpcomingPayment(id: card.id.rawValue.uuidString, name: model.name(card.account),
                                   amount: Money(minorUnits: min(balance.minorUnits, card.minimum.minorUnits), currency: model.currency), date: card.due)
        }
        due += model.planning.loans.compactMap { loan in
            guard let balance = try? model.planningBalance(loan.account, through: today),
                  let schedule = try? loan.schedule(outstanding: balance, startingAt: today),
                  let first = schedule.first, first.date <= last,
                  let payment = try? first.principal.adding(first.interest) else { return nil }
            return UpcomingPayment(id: loan.id.uuidString, name: model.name(loan.account), amount: payment, date: first.date)
        }
        due += model.planning.recurring.flatMap { plan -> [UpcomingPayment] in
            guard let dates = try? plan.occurrences(from: today, through: last) else { return [] }
            return dates.filter { !model.planning.isConfirmed(plan.id, on: $0) }.map { day in
                UpcomingPayment(id: "\(plan.id)-\(day.key)", name: plan.name, amount: plan.amount, date: day)
            }
        }
        return due.sorted { ($0.date, $0.id) < ($1.date, $1.id) }
    }

    private struct UpcomingPayment: Identifiable {
        let id: String
        let name: String
        let amount: Money
        let date: AccountingDate
    }
}

enum WorkspacePlanDates {
    static func nextMonth(after date: AccountingDate) throws -> AccountingDate {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        guard let instant = WorkspaceDates.instant(date),
              let next = calendar.date(byAdding: .month, value: 1, to: instant) else { throw AccountingDateError.outOfRange }
        return try WorkspaceDates.day(next)
    }
}

extension LedgerWorkspaceModel {
    func planningBalance(_ id: AccountID, through day: AccountingDate) throws -> Money {
        guard let book else { throw WorkspaceError.ledgerUnavailable }
        let balances = try BalanceAggregation(snapshot: book.snapshot, chart: book.chart, through: day)
        return balances.normalBalances[id] ?? Money(minorUnits: 0, currency: currency)
    }
}
