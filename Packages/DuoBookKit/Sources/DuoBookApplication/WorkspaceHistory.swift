import FinancialCore
import Foundation
import LedgerDomain

extension WorkspacePlanning {
    package func journalEntries(chart: ChartOfAccounts, currency: Currency) throws -> [UUID: JournalEntry] {
        let journal = ActivityJournal(chart: chart, currency: currency)
        var investments = InvestmentHistory(plan: self, currency: currency)
        var debts = DebtHistory(plan: self, journal: journal)
        var result: [UUID: JournalEntry] = [:]
        var ids: Set<UUID> = []
        var dates: [UUID: Set<AccountingDate>] = [:]
        for activity in activities {
            guard ids.insert(activity.id).inserted else { throw PlanningError.inconsistentHistory }
            let entry: JournalEntry?
            switch activity.event {
            case .buy(_, _, _, _, let cash):
                _ = try journal.account(cash, cash: true)
                entry = try investments.lines(activity).map { try journal.entry(activity, $0, title: "Buy shares") }
            case .sell(_, _, _, _, let cash, let income):
                _ = try journal.account(cash, cash: true)
                _ = try journal.account(income, type: .income)
                entry = try investments.lines(activity).map { try journal.entry(activity, $0, title: "Sell shares") }
            case .split:
                _ = try investments.lines(activity)
                entry = nil
            case .transfer:
                entry = try investments.lines(activity).map { try journal.entry(activity, $0, title: "Transfer shares") }
            case .dividend(_, _, _, let cash, let income, let tax):
                _ = try journal.account(cash, cash: true)
                _ = try journal.account(income, type: .income)
                _ = try journal.account(tax, type: .expense)
                entry = try investments.lines(activity).map { try journal.entry(activity, $0, title: "Dividend") }
            case .cardCharge, .cardRefund, .cardPayment, .loanDraw, .loanPayment:
                entry = try debts.lines(activity).map { try journal.entry(activity, $0, title: activity.event.title) }
            case .regular(let debit, let credit, let amount):
                entry = try journal.regular(activity, debit: debit, credit: credit, amount: amount)
            case .occurrence(let template, let debit, let credit, let amount):
                guard dates[template, default: []].insert(activity.date).inserted else { throw PlanningError.invalidOccurrence }
                entry = try journal.regular(activity, debit: debit, credit: credit, amount: amount)
            }
            result[activity.id] = entry
        }
        return result
    }

    package func checkJournal(_ snapshot: LedgerSnapshot, chart: ChartOfAccounts) throws {
        let expected = try journalEntries(chart: chart, currency: snapshot.baseCurrency)
        let expectedIDs = Set(expected.values.map(\.id))
        let dedicated = Set(holdings.map(\.account) + cards.map(\.account) + loans.map(\.account))
        let actual = Dictionary(uniqueKeysWithValues: snapshot.entries.map { ($0.id, $0) })
        for entry in expected.values {
            guard actual[entry.id] == entry else { throw PlanningError.inconsistentHistory }
        }
        for entry in snapshot.entries {
            if case .reversal(let original) = entry.kind, expectedIDs.contains(original) {
                throw PlanningError.inconsistentHistory
            }
            if !expectedIDs.contains(entry.id), entry.postings.contains(where: { dedicated.contains($0.accountID) }) {
                throw PlanningError.inconsistentHistory
            }
        }
    }
}

private extension WorkspaceActivity.Event {
    var title: String {
        switch self {
        case .cardCharge: "Card purchase"
        case .cardRefund: "Card refund"
        case .cardPayment: "Card payment"
        case .loanDraw: "Loan proceeds"
        case .loanPayment: "Loan payment"
        default: "Journal activity"
        }
    }
}
