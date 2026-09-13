import DuoBookApplication
import FinancialCore
import FinancialReporting
import LedgerDomain
import SwiftUI

struct WorkspaceDebts: View {
    let model: LedgerWorkspaceModel
    @State private var editor: Editor?

    var body: some View {
        List {
            Section {
                Button("Set Up Card") { editor = .card(nil) }
                Button("Set Up Loan") { editor = .loan }
                if !model.planning.cards.isEmpty || !model.planning.loans.isEmpty {
                    Button("Record Card or Loan Activity") { editor = .activity }
                }
            } footer: {
                Text("Choose a separate liability account for each card statement or loan.")
            }
            if let today = try? WorkspaceDates.day(.now) {
                ForEach(model.planning.cards) { card in
                    Section(model.name(card.account)) {
                        if let balance = try? model.planningBalance(card.account, through: today) {
                            if balance.minorUnits < 0, let credit = try? balance.negated() {
                                MoneyRow(String(localized: "Credit balance"), credit)
                            } else {
                                MoneyRow(String(localized: "Outstanding"), balance)
                            }
                        }
                        if let statement = try? model.planningBalance(card.account, through: card.statementThrough) {
                            MoneyRow(String(localized: "Balance at statement close"), statement)
                        }
                        MoneyRow(String(localized: "Credit limit"), card.limit)
                        MoneyRow(String(localized: "Statement minimum"), card.minimum)
                        LabeledContent("Payment due", value: WorkspaceDates.label(card.due))
                        Button("Update Statement") { editor = .card(card) }
                    }
                }
                ForEach(model.planning.loans) { loan in
                    NavigationLink(model.name(loan.account)) { WorkspaceLoanDetail(model: model, loan: loan, today: today) }
                }
            }
        }
        .navigationTitle("Cards and Loans")
        .sheet(item: $editor) { item in
            switch item {
            case .card(let prior): WorkspaceDebtPlanForm(model: model, card: prior, isLoan: false)
            case .loan: WorkspaceDebtPlanForm(model: model, card: nil, isLoan: true)
            case .activity: WorkspaceDebtActivityForm(model: model)
            }
        }
    }

    private enum Editor: Identifiable {
        case card(CardPlan?), loan, activity
        var id: String {
            switch self {
            case .card: "card"
            case .loan: "loan"
            case .activity: "activity"
            }
        }
    }
}

private struct WorkspaceLoanDetail: View {
    let model: LedgerWorkspaceModel
    let loan: LoanPlan
    let today: AccountingDate

    var body: some View {
        List {
            Section("Agreement") {
                MoneyRow(String(localized: "Original principal"), loan.amount)
                LabeledContent("Annual interest", value: loan.annualRate.formatted(.percent))
                LabeledContent("Monthly installments", value: loan.installments.formatted())
            }
            if let actual = try? model.planningBalance(loan.account, through: today) {
                Section("Actuals") { MoneyRow(String(localized: "Outstanding principal"), actual) }
                if let rows = try? loan.schedule(outstanding: actual, startingAt: today), !rows.isEmpty {
                    Section("Projected payments") {
                        ForEach(rows) { row in
                            VStack(alignment: .leading) {
                                Text(WorkspaceDates.label(row.date)).font(.headline)
                                MoneyRow(String(localized: "Principal"), row.principal)
                                MoneyRow(String(localized: "Interest"), row.interest)
                                MoneyRow(String(localized: "Remaining"), row.remaining)
                            }
                        }
                    }
                }
                let actualPayments = model.planning.activities.filter {
                    if case .loanPayment(let id, _, _, _, _, _) = $0.event { return id == loan.id }
                    return false
                }
                if !actualPayments.isEmpty {
                    Section("Payments posted") {
                        ForEach(actualPayments.reversed()) { activity in
                            if case .loanPayment(_, _, _, let principal, let interest, let penalty) = activity.event {
                                VStack(alignment: .leading) {
                                    Text(WorkspaceDates.label(activity.date)).font(.headline)
                                    MoneyRow(String(localized: "Principal"), principal)
                                    MoneyRow(String(localized: "Interest"), interest)
                                    if penalty.minorUnits != 0 { MoneyRow(String(localized: "Penalty"), penalty) }
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(model.name(loan.account))
    }
}

private struct WorkspaceDebtPlanForm: View {
    let model: LedgerWorkspaceModel
    let card: CardPlan?
    let isLoan: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var account: AccountID?
    @State private var amount = ""
    @State private var secondary = ""
    @State private var installments = ""
    @State private var due = Date.now
    @State private var close = Date.now

    var body: some View {
        NavigationStack {
            Form {
                WorkspaceAccountPicker("Liability account", selection: $account, accounts: liabilities, model: model)
                    .disabled(card != nil)
                TextField(isLoan ? "Contract principal" : "Credit limit", text: $amount).keyboardType(.decimalPad)
                TextField(isLoan ? "Annual interest (%)" : "Statement minimum", text: $secondary).keyboardType(.decimalPad)
                if isLoan {
                    TextField("Monthly installments", text: $installments).keyboardType(.numberPad)
                } else {
                    DatePicker("Statement closed", selection: $close, displayedComponents: .date)
                }
                DatePicker(isLoan ? "First payment due" : "Payment due", selection: $due, displayedComponents: .date)
                WorkspaceActionButton("Save") {
                    try await model.savePlan(change())
                    dismiss()
                }
                .disabled(account == nil || amount.isEmpty)
            }
            .navigationTitle(isLoan ? "Loan Terms" : "Card Statement")
            .toolbar { Button("Cancel") { dismiss() } }
            .onAppear {
                guard let card else { return }
                account = card.account
                amount = WorkspacePlanNumber.display(card.limit)
                secondary = WorkspacePlanNumber.display(card.minimum)
                close = WorkspaceDates.instant(card.statementThrough) ?? .now
                due = WorkspaceDates.instant(card.due) ?? .now
            }
        }
    }

    private var liabilities: [LedgerDomain.LedgerAccount] {
        let linked = Set(model.planning.cards.map(\.account) + model.planning.loans.map(\.account))
        return model.bookCurrencyAccounts.filter { $0.classification.type == .liability &&
            (!linked.contains($0.id) || $0.id == card?.account) }
    }

    private func change() throws -> WorkspacePlanChange {
        guard let account else { throw PlanningError.invalidAccount }
        let amount = try WorkspaceAmount.parse(amount, currency: model.currency)
        let day = try WorkspaceDates.day(due)
        if isLoan {
            guard let installments = Int(installments) else { throw PlanningError.invalidPlan }
            let rate = try WorkspaceAmount.rate(secondary.isEmpty ? "0" : secondary, allowZero: true) / 100
            return .loan(LoanPlan(account: account, amount: amount, annualRate: rate, firstDue: day, installments: installments))
        }
        let minimum = try WorkspaceAmount.parse(secondary.isEmpty ? "0" : secondary, currency: model.currency)
        return .card(try CardPlan(account: account, limit: amount, statementThrough: WorkspaceDates.day(close), due: day, minimum: minimum))
    }
}

private struct WorkspaceDebtActivityForm: View {
    let model: LedgerWorkspaceModel
    @Environment(\.dismiss) private var dismiss
    @State private var kind: Kind = .charge
    @State private var card: AccountID?
    @State private var cash: AccountID?
    @State private var other: AccountID?
    @State private var loan: UUID?
    @State private var original: UUID?
    @State private var date = Date.now
    @State private var amount = ""
    @State private var interest = ""
    @State private var penalty = ""
    @State private var memo = ""
    @State private var pending: WorkspaceActivity?

    var body: some View {
        NavigationStack {
            Form {
                if let pending {
                    WorkspaceActionButton("Retry Recording") { try await post(pending) }
                    Button("Edit Inputs") { self.pending = nil }
                } else {
                    Picker("Activity", selection: $kind) {
                        ForEach(Kind.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                    }
                    inputs
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    TextField("Memo", text: $memo)
                    WorkspaceActionButton("Post Activity") {
                        let activity = try WorkspaceActivity(date: WorkspaceDates.day(date), event: event(), memo: memo)
                        pending = activity
                        try await post(activity)
                    }
                }
            }
            .navigationTitle("Card or Loan Activity")
            .toolbar { Button("Cancel") { dismiss() } }
        }
    }

    @ViewBuilder
    private var inputs: some View {
        switch kind {
        case .charge, .cardPayment:
            WorkspaceAccountPicker("Card", selection: $card,
                                   accounts: model.bookCurrencyAccounts.filter { item in
                                       model.planning.cards.contains { $0.account == item.id }
                                   }, model: model)
        case .refund:
            Picker("Original card purchase", selection: $original) {
                Text("Choose").tag(nil as UUID?)
                ForEach(model.planning.activities.reversed()) { activity in
                    if case .cardCharge(let card, let account, let amount) = activity.event {
                        Text("\(WorkspaceDates.label(activity.date)) · \(model.name(card)) · \(model.name(account)) · \(amount.display)")
                            .tag(Optional(activity.id))
                    }
                }
            }
        case .draw, .loanPayment:
            Picker("Loan", selection: $loan) {
                Text("Choose").tag(nil as UUID?)
                ForEach(model.planning.loans) { item in Text(model.name(item.account)).tag(Optional(item.id)) }
            }
        }
        if kind == .cardPayment || kind == .draw || kind == .loanPayment {
            WorkspaceAccountPicker("Cash account", selection: $cash, accounts: model.bookCurrencyAccounts.filter(\.isCash), model: model)
        }
        if kind == .charge || kind == .loanPayment {
            WorkspaceAccountPicker(kind == .charge ? "Purchase category" : "Interest and penalty expense",
                                   selection: $other, accounts: model.bookCurrencyAccounts.filter {
                                       $0.classification.type == .expense || (kind == .charge && !$0.isCash && $0.classification.type == .asset)
                                   }, model: model)
        }
        if kind != .draw { TextField(kind == .loanPayment ? "Principal" : "Amount", text: $amount).keyboardType(.decimalPad) }
        if kind == .loanPayment {
            TextField("Interest", text: $interest).keyboardType(.decimalPad)
            TextField("Penalty", text: $penalty).keyboardType(.decimalPad)
        }
        if kind == .cardPayment {
            TextField("Issuer's investing portion (optional)", text: $interest).keyboardType(.decimalPad)
        }
    }

    private func event() throws -> WorkspaceActivity.Event {
        switch kind {
        case .charge:
            guard let card, let other else { throw PlanningError.invalidAccount }
            return try .cardCharge(card, other, money(amount))
        case .refund:
            guard let original else { throw PlanningError.unknownRecord }
            return try .cardRefund(original, money(amount))
        case .cardPayment:
            guard let card, let cash else { throw PlanningError.invalidAccount }
            return try .cardPayment(card, cash, money(amount), investing: interest.isEmpty ? nil : money(interest))
        case .draw:
            guard let loan, let cash else { throw PlanningError.invalidAccount }
            return .loanDraw(loan, cash)
        case .loanPayment:
            guard let loan, let cash, let other else { throw PlanningError.invalidAccount }
            return try .loanPayment(loan, cash, other, principal: money(amount), interest: money(interest), penalty: money(penalty))
        }
    }

    private func money(_ value: String) throws -> Money {
        try WorkspaceAmount.parse(value.isEmpty ? "0" : value, currency: model.currency)
    }

    private func post(_ activity: WorkspaceActivity) async throws {
        try await model.recordActivity(activity)
        dismiss()
    }

    private enum Kind: String, CaseIterable, Identifiable {
        case charge = "Card Purchase", refund = "Card Refund", cardPayment = "Card Payment",
             draw = "Receive Loan", loanPayment = "Loan Payment"
        var id: Self { self }
    }
}
