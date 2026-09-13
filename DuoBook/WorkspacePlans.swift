import DuoBookApplication
import FinancialCore
import LedgerDomain
import SwiftUI

struct WorkspacePlans: View {
    enum Kind: String, Identifiable { case budget = "Budgets", goal = "Goals", recurring = "Recurring Transactions"; var id: Self { self } }

    let model: LedgerWorkspaceModel
    let kind: Kind
    @State private var editor: Editor?

    var body: some View {
        List {
            if let today = try? WorkspaceDates.day(.now) {
                switch kind {
                case .budget:
                    ForEach(model.planning.budgets) { budget in
                        Button { editor = .budget(budget) } label: { budgetRow(budget, today: today) }
                            .buttonStyle(.plain)
                    }
                case .goal:
                    ForEach(model.planning.goals) { goal in
                        Button { editor = .goal(goal) } label: { goalRow(goal, today: today) }
                            .buttonStyle(.plain)
                    }
                case .recurring:
                    ForEach(model.planning.recurring) { rule in
                        Section {
                            Button { editor = .recurring(rule) } label: { MoneyRow(rule.name, rule.amount) }
                            if let periods = try? rule.occurrences(from: rule.start, through: today),
                               let due = periods.first(where: { !model.planning.isConfirmed(rule.id, on: $0) }) {
                                LabeledContent("Due", value: WorkspaceDates.label(due))
                                WorkspaceActionButton("Confirm and Post") {
                                    try await model.confirm(rule.id, date: due, today: today)
                                }
                            } else {
                                Text("No due transactions to post.")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(LocalizedStringKey(kind.rawValue))
        .toolbar {
            Button("Add", systemImage: "plus") {
                switch kind {
                case .budget: editor = .budget(nil)
                case .goal: editor = .goal(nil)
                case .recurring: editor = .recurring(nil)
                }
            }
        }
        .sheet(item: $editor) { WorkspacePlanForm(model: model, editor: $0) }
    }

    private func budgetRow(_ budget: SpendingBudget, today: AccountingDate) -> some View {
        VStack(alignment: .leading) {
            MoneyRow(model.name(budget.account), budget.limit)
            Text("\(WorkspaceDates.label(budget.period.start)) – \(WorkspaceDates.label(budget.period.end))")
                .font(.caption).foregroundStyle(.secondary)
            if let book = model.book,
               let spent = try? book.planning.spent(on: budget, in: book.snapshot, chart: book.chart, through: today),
               let remaining = try? budget.limit.subtracting(spent) {
                MoneyRow(String(localized: "Used"), spent)
                MoneyRow(String(localized: "Remaining"), remaining)
                if remaining.minorUnits < 0 {
                    Label("Over budget", systemImage: "exclamationmark.circle").foregroundStyle(.orange)
                } else if remaining.majorUnits <= budget.limit.majorUnits / 5 {
                    Label("At least 80% used", systemImage: "exclamationmark.circle").foregroundStyle(.orange)
                }
            }
        }
    }

    private func goalRow(_ goal: SavingsGoal, today: AccountingDate) -> some View {
        VStack(alignment: .leading) {
            MoneyRow(goal.name, goal.target)
            MoneyRow(String(localized: "Allocated"), goal.allocation)
            LabeledContent("Target date", value: WorkspaceDates.label(goal.due))
            if let contribution = try? goal.monthlyContribution(asOf: today), contribution.minorUnits > 0 {
                MoneyRow(String(localized: "Per month needed"), contribution)
            } else if goal.allocation.minorUnits < goal.target.minorUnits && goal.due <= today {
                Text("Overdue").foregroundStyle(.orange)
            }
            if let book = model.book,
               let shortfall = try? book.planning.allocationShortfall(for: goal.account, in: book.snapshot, chart: book.chart, asOf: today),
               shortfall.minorUnits > 0 {
                MoneyRow(String(localized: "Cash account shortfall"), shortfall)
            }
        }
    }

    enum Editor: Identifiable {
        case budget(SpendingBudget?), goal(SavingsGoal?), recurring(RecurringTransaction?)
        var id: Kind {
            switch self { case .budget: .budget; case .goal: .goal; case .recurring: .recurring }
        }
    }
}

private struct WorkspacePlanForm: View {
    let model: LedgerWorkspaceModel
    let editor: WorkspacePlans.Editor
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var amount = ""
    @State private var allocated = ""
    @State private var account: AccountID?
    @State private var credit: AccountID?
    @State private var start = Date.now
    @State private var end = Date.now
    @State private var frequency = RecurringTransaction.Frequency.monthly
    @State private var annual = false
    @State private var id = UUID()

    var body: some View {
        NavigationStack {
            Form {
                if editor.id != .budget { TextField("Name", text: $name) }
                WorkspaceAccountPicker(editor.id == .recurring ? "Debit account" : "Account", selection: $account,
                                       accounts: available, model: model)
                TextField(editor.id == .goal ? "Target" : "Amount", text: $amount).keyboardType(.decimalPad)
                switch editor.id {
                case .budget:
                    Picker("Period", selection: $annual) {
                        Text("Monthly").tag(false)
                        Text("Annual").tag(true)
                    }
                    DatePicker("Period date", selection: $start, displayedComponents: .date)
                case .goal:
                    TextField("Virtual allocation", text: $allocated).keyboardType(.decimalPad)
                    DatePicker("Target date", selection: $end, displayedComponents: .date)
                    Text("Allocations reserve part of a cash balance for planning.")
                        .foregroundStyle(.secondary)
                case .recurring:
                    WorkspaceAccountPicker("Credit account", selection: $credit,
                                           accounts: model.regularPostingAccounts.filter { $0.isCash || $0.classification.type == .income },
                                           model: model)
                    DatePicker("First date", selection: $start, displayedComponents: .date)
                    Picker("Repeats", selection: $frequency) {
                        Text("Monthly").tag(RecurringTransaction.Frequency.monthly)
                        Text("Annually").tag(RecurringTransaction.Frequency.annually)
                    }
                }
                WorkspaceActionButton("Save Plan") {
                    try await model.savePlan(change())
                    dismiss()
                }
                .disabled(account == nil || amount.isEmpty)
            }
            .navigationTitle(LocalizedStringKey(editor.id.rawValue))
            .toolbar { Button("Cancel") { dismiss() } }
            .onAppear(perform: load)
        }
    }

    private var available: [LedgerDomain.LedgerAccount] {
        switch editor.id {
        case .budget: model.accounts.filter { $0.classification.type == .expense }
        case .goal: model.bookCurrencyAccounts.filter(\.isCash)
        case .recurring: model.regularPostingAccounts.filter { $0.isCash || $0.classification.type == .expense }
        }
    }

    private func change() throws -> WorkspacePlanChange {
        guard let account else { throw PlanningError.invalidAccount }
        let amount = try WorkspaceAmount.parse(amount, currency: model.currency)
        switch editor.id {
        case .budget:
            let day = try WorkspaceDates.day(start)
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = .gmt
            let month = annual ? 12 : day.month
            let last = try AccountingDate(year: day.year, month: month,
                                          day: annual ? 31 : calendar.range(of: .day, in: .month, for: start)?.count ?? 28)
            let first = try AccountingDate(year: day.year, month: annual ? 1 : day.month, day: 1)
            return .budget(try SpendingBudget(id: id, account: account, limit: amount, period: AccountingPeriod(start: first, end: last)))
        case .goal:
            let reserve = try WorkspaceAmount.parse(allocated.isEmpty ? "0" : allocated, currency: model.currency)
            return .goal(try SavingsGoal(id: id, name: name, target: amount, due: WorkspaceDates.day(end), account: account, allocation: reserve))
        case .recurring:
            guard let credit else { throw PlanningError.invalidAccount }
            return .recurring(try RecurringTransaction(id: id, name: name, start: WorkspaceDates.day(start), frequency: frequency,
                                                       debit: account, credit: credit, amount: amount))
        }
    }

    private func load() {
        switch editor {
        case .budget(let value?):
            id = value.id; account = value.account; amount = WorkspacePlanNumber.display(value.limit)
            start = WorkspaceDates.instant(value.period.start) ?? .now
            annual = value.period.start.month != value.period.end.month
        case .goal(let value?):
            id = value.id; account = value.account; name = value.name; amount = WorkspacePlanNumber.display(value.target)
            allocated = WorkspacePlanNumber.display(value.allocation); end = WorkspaceDates.instant(value.due) ?? .now
        case .recurring(let value?):
            id = value.id; account = value.debit; credit = value.credit; name = value.name; amount = WorkspacePlanNumber.display(value.amount)
            start = WorkspaceDates.instant(value.start) ?? .now; frequency = value.frequency
        default: break
        }
    }
}

enum WorkspacePlanNumber {
    static func display(_ value: Money) -> String { value.majorUnits.formatted(.number.grouping(.never)) }
}
