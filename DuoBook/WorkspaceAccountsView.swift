import FinancialCore
import FinancialReporting
import LedgerDomain
import SwiftUI

struct WorkspaceAccountsView: View {
    let model: LedgerWorkspaceModel
    @State private var adding = false
    @State private var opening = false

    var body: some View {
        List {
            if let book = model.book {
                let balances = Result { try BalanceAggregation(snapshot: book.snapshot, chart: book.chart) }
                if case .failure(let error) = balances {
                    Text(workspaceMessage(error)).foregroundStyle(.secondary)
                }
                ForEach(LedgerDomain.AccountType.allCases, id: \.self) { type in
                    let group = model.accounts.filter { $0.classification.type == type }
                    if !group.isEmpty {
                        Section(type.localizedTitle) {
                            ForEach(group, id: \.id) { account in
                                NavigationLink {
                                    WorkspaceAccountDetail(model: model, account: account)
                                } label: {
                                    if let amount = (try? balances.get())?.normalBalances[account.id] {
                                        MoneyRow(model.name(account.id), amount)
                                    } else {
                                        Text(model.name(account.id))
                                    }
                                }
                            }
                        }
                    }
                }
                if book.snapshot.revision == 0 {
                    Button("Record Opening Cash") { opening = true }
                }
            }
        }
        .navigationTitle("Accounts")
        .toolbar {
            Button { adding = true } label: { Label("Add Account", systemImage: "plus") }
                .accessibilityIdentifier("accounts.add")
        }
        .sheet(isPresented: $adding) { WorkspaceAccountForm(model: model) }
        .sheet(isPresented: $opening) { WorkspaceOpeningForm(model: model) }
    }
}

private struct WorkspaceAccountDetail: View {
    let model: LedgerWorkspaceModel
    let account: LedgerAccount

    var body: some View {
        List {
            LabeledContent("Type", value: account.classification.type.localizedTitle)
            LabeledContent("Currency", value: (account.currency ?? model.currency).rawValue)
            if let position = (try? model.reports().foreignValuation(through: WorkspaceDates.day(.now)))?
                .positions.first(where: { $0.id == account.id }) {
                MoneyRow(String(localized: "Native balance"), position.native)
                MoneyRow(String(localized: "Carrying amount"), position.carrying)
            }
            LabeledContent("Role", value: account.role == .group ? "Group" : "Posting")
            if let parent = account.parentID {
                LabeledContent("Parent", value: model.name(parent))
            }
            if account.isCash {
                Text("Included in cash and cash equivalents")
            }
            if account.role == .group {
                Section("Subaccounts") {
                    ForEach(model.accounts.filter { $0.parentID == account.id }, id: \.id) { child in
                        NavigationLink(model.name(child.id)) { WorkspaceAccountDetail(model: model, account: child) }
                    }
                }
            } else {
                Section("Account ledger") {
                    if let book = model.book,
                       let first = book.snapshot.entries.map(\.effectiveDate).min(),
                       let last = book.snapshot.entries.map(\.effectiveDate).max() {
                        switch Result(catching: {
                            try model.reports().ledger(for: account.id, in: AccountingPeriod(start: first, end: last))
                        }) {
                        case .success(let ledger):
                            MoneyRow(String(localized: "Ending balance"), ledger.endingBalance)
                            ForEach(ledger.lines.reversed(), id: \.posting.id) { line in
                                if let entry = book.snapshot.entries.first(where: { $0.id == line.entryID }) {
                                    NavigationLink {
                                        WorkspaceEntryDetail(model: model, entry: entry)
                                    } label: {
                                        MoneyRow("\(WorkspaceDates.label(line.effectiveDate)) \(line.posting.side.localizedTitle)",
                                                 line.posting.baseAmount)
                                    }
                                }
                            }
                        case .failure(let error): Text(workspaceMessage(error))
                        }
                    } else {
                        Text("No postings yet.")
                    }
                }
            }
        }
        .navigationTitle(model.name(account.id))
    }
}

private struct WorkspaceAccountForm: View {
    let model: LedgerWorkspaceModel
    @Environment(\.dismiss) private var dismiss
    @State private var id = AccountID()
    @State private var name = ""
    @State private var type = LedgerDomain.AccountType.asset
    @State private var group = false
    @State private var parent: AccountID?
    @State private var cash = false
    @State private var foreign = false

    private var canBeForeign: Bool {
        !group && (type == .liability || (type == .asset && cash))
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name).accessibilityIdentifier("account.name")
                Picker("Type", selection: $type) {
                    ForEach(LedgerDomain.AccountType.allCases, id: \.self) { type in
                        Text(type.localizedTitle).tag(type)
                    }
                }
                Toggle("Group account", isOn: $group)
                if type == .asset && !group { Toggle("Cash or cash equivalent", isOn: $cash) }
                if canBeForeign, let currency = model.foreignCurrency {
                    Toggle("Foreign currency (\(currency.rawValue))", isOn: $foreign)
                }
                let parents = model.accounts.filter { $0.role == .group && $0.classification.type == type }
                if !parents.isEmpty {
                    WorkspaceAccountPicker("Parent group", selection: $parent, accounts: parents, model: model, emptyLabel: "None")
                }
                WorkspaceActionButton("Save Account", id: "account.save") {
                    try await model.addAccount(id: id, name: name, type: type, role: group ? .group : .posting,
                                               parent: parent, cash: type == .asset && !group && cash,
                                               currency: foreign && canBeForeign ? model.foreignCurrency : nil)
                    dismiss()
                }
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .navigationTitle("New Account")
            .toolbar { Button("Cancel") { dismiss() } }
            .onChange(of: type) { parent = nil }
        }
    }
}

struct WorkspaceAccountPicker: View {
    let title: String
    @Binding var selection: AccountID?
    let accounts: [LedgerAccount]
    let model: LedgerWorkspaceModel
    var emptyLabel = "Choose"

    init(_ title: String, selection: Binding<AccountID?>, accounts: [LedgerAccount], model: LedgerWorkspaceModel, emptyLabel: String = "Choose") {
        self.title = title
        _selection = selection
        self.accounts = accounts
        self.model = model
        self.emptyLabel = emptyLabel
    }

    var body: some View {
        Picker(title, selection: $selection) {
            Text(emptyLabel).tag(nil as AccountID?)
            ForEach(accounts, id: \.id) { account in Text(model.name(account.id)).tag(Optional(account.id)) }
        }
    }
}

private struct WorkspaceOpeningForm: View {
    let model: LedgerWorkspaceModel
    @Environment(\.dismiss) private var dismiss
    @State private var id = JournalEntryID()
    @State private var account: AccountID?
    @State private var equity: AccountID?
    @State private var date = Date.now
    @State private var amount = ""

    var body: some View {
        NavigationStack {
            Form {
                WorkspaceAccountPicker("Cash account", selection: $account, accounts: model.bookCurrencyAccounts.filter(\.isCash), model: model)
                WorkspaceAccountPicker("Opening equity", selection: $equity,
                                       accounts: model.postingAccounts.filter { $0.classification.type == .equity }, model: model)
                TextField("Amount", text: $amount).keyboardType(.decimalPad)
                DatePicker("Opening date", selection: $date, displayedComponents: .date)
                WorkspaceActionButton("Record Opening Cash") {
                    guard let account, let equity else { throw WorkspaceError.invalidAccounts }
                    try await model.openCash(account: account, equity: equity, date: WorkspaceDates.day(date),
                                             amount: WorkspaceAmount.parse(amount, currency: model.currency), id: id)
                    dismiss()
                }
            }
            .navigationTitle("Opening Cash")
            .toolbar { Button("Cancel") { dismiss() } }
        }
    }
}

extension LedgerDomain.AccountType {
    var localizedTitle: String {
        switch self {
        case .asset: String(localized: "Asset")
        case .liability: String(localized: "Liability")
        case .equity: String(localized: "Equity")
        case .income: String(localized: "Income")
        case .expense: String(localized: "Expense")
        }
    }
}

extension LedgerDomain.PostingSide {
    var localizedTitle: String {
        switch self {
        case .debit: String(localized: "Debit")
        case .credit: String(localized: "Credit")
        }
    }
}
