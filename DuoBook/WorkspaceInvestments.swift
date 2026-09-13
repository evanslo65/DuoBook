import DuoBookApplication
import FinancialCore
import LedgerDomain
import SwiftUI

struct WorkspaceInvestments: View {
    let model: LedgerWorkspaceModel
    @State private var editor: Editor?

    var body: some View {
        List {
            Section {
                Button("Add Holding") { editor = .holding }
                if !model.planning.holdings.isEmpty { Button("Record Investment Activity") { editor = .activity } }
            } footer: {
                Text("Use a separate noncash asset account for each holding. Trades settle immediately in the book currency.")
            }
            if let today = try? WorkspaceDates.day(.now) {
                switch Result(catching: { try model.planning.investments(through: today, currency: model.currency) }) {
                case .success(let holdings):
                    ForEach(holdings) { row in
                        Section("\(row.holding.security.symbol) · \(row.holding.broker)") {
                            LabeledContent("Shares", value: row.quantity.formatted())
                            MoneyRow(String(localized: "Carrying cost"), row.basis)
                            MoneyRow(String(localized: "Realized gain or loss"), row.realized)
                            MoneyRow(String(localized: "Net dividends"), row.dividends)
                            if let value = row.marketValue, let unrealized = row.unrealized, let day = row.quoteDate {
                                MoneyRow(String(localized: "Market value"), value)
                                MoneyRow(String(localized: "Unrealized gain or loss"), unrealized)
                                LabeledContent(day < today ? "Earlier quote" : "Quote date", value: WorkspaceDates.label(day))
                            } else if row.quantity > 0 {
                                Label("No price for this date", systemImage: "exclamationmark.circle").foregroundStyle(.secondary)
                            }
                        }
                    }
                case .failure(let error): Text(workspaceMessage(error))
                }
            }
        }
        .navigationTitle("Stocks and ETFs")
        .sheet(item: $editor) { item in
            switch item {
            case .holding: WorkspaceHoldingForm(model: model)
            case .activity: WorkspaceInvestmentForm(model: model)
            }
        }
    }

    private enum Editor: String, Identifiable { case holding, activity; var id: Self { self } }
}

private struct WorkspaceHoldingForm: View {
    let model: LedgerWorkspaceModel
    @Environment(\.dismiss) private var dismiss
    @State private var symbol = ""
    @State private var exchange = ""
    @State private var broker = ""
    @State private var kind = InvestmentSecurity.Kind.stock
    @State private var account: AccountID?

    var body: some View {
        NavigationStack {
            Form {
                TextField("Symbol", text: $symbol).textInputAutocapitalization(.characters)
                TextField("Exchange", text: $exchange).textInputAutocapitalization(.characters)
                TextField("Broker", text: $broker)
                Picker("Instrument", selection: $kind) {
                    Text("Stock").tag(InvestmentSecurity.Kind.stock)
                    Text("ETF").tag(InvestmentSecurity.Kind.etf)
                }
                WorkspaceAccountPicker("Holding account", selection: $account,
                                       accounts: model.bookCurrencyAccounts.filter { !$0.isCash && $0.classification.type == .asset &&
                                           !model.planning.holdings.map(\.account).contains($0.id) }, model: model)
                WorkspaceActionButton("Save Holding") {
                    guard let account else { throw PlanningError.invalidAccount }
                    let security = InvestmentSecurity(symbol: symbol, exchange: exchange, kind: kind)
                    try await model.savePlan(.holding(InvestmentHolding(security: security, broker: broker, account: account)))
                    dismiss()
                }
                .disabled(symbol.isEmpty || exchange.isEmpty || broker.isEmpty || account == nil)
            }
            .navigationTitle("New Holding")
            .toolbar { Button("Cancel") { dismiss() } }
        }
    }
}

private struct WorkspaceInvestmentForm: View {
    let model: LedgerWorkspaceModel
    @Environment(\.dismiss) private var dismiss
    @State private var mode = Mode.buy
    @State private var holding: UUID?
    @State private var destination: UUID?
    @State private var cash: AccountID?
    @State private var income: AccountID?
    @State private var expense: AccountID?
    @State private var date = Date.now
    @State private var units = ""
    @State private var gross = ""
    @State private var fee = ""
    @State private var ratio = ""
    @State private var pending: WorkspaceActivity?

    var body: some View {
        NavigationStack {
            Form {
                if let pending {
                    Text("The activity is ready to retry. This uses the same transaction identity.")
                    WorkspaceActionButton("Retry Recording") { try await record(pending) }
                    Button("Edit Inputs") { self.pending = nil }
                } else {
                    Picker("Activity", selection: $mode) {
                        ForEach(Mode.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                    }
                    holdingPicker("Holding", selection: $holding)
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    inputs
                    WorkspaceActionButton(mode == .quote ? "Save Quote" : "Record Activity") {
                        try await save()
                    }
                    .disabled(holding == nil)
                }
            }
            .navigationTitle("Investment Activity")
            .toolbar { Button("Cancel") { dismiss() } }
        }
    }

    @ViewBuilder
    private var inputs: some View {
        switch mode {
        case .quote:
            TextField("Price per share", text: $gross).keyboardType(.decimalPad)
        case .split:
            TextField("New shares in ratio", text: $units).keyboardType(.numberPad)
            TextField("Old shares in ratio", text: $ratio).keyboardType(.numberPad)
        case .transfer:
            holdingPicker("Destination holding", selection: $destination)
            TextField("Shares", text: $units).keyboardType(.decimalPad)
        case .buy, .sell, .dividend:
            if mode != .dividend { TextField("Shares", text: $units).keyboardType(.decimalPad) }
            TextField(mode == .dividend ? "Gross dividend" : "Gross trade amount", text: $gross).keyboardType(.decimalPad)
            TextField(mode == .dividend ? "Tax withheld (optional)" : "Fees and trade taxes (optional)", text: $fee).keyboardType(.decimalPad)
            WorkspaceAccountPicker("Broker cash", selection: $cash, accounts: model.bookCurrencyAccounts.filter(\.isCash), model: model)
            if mode == .sell || mode == .dividend {
                WorkspaceAccountPicker(mode == .dividend ? "Dividend income" : "Gain or loss income",
                                       selection: $income, accounts: model.bookCurrencyAccounts.filter { $0.classification.type == .income },
                                       model: model)
            }
            if mode == .dividend {
                WorkspaceAccountPicker("Withholding expense", selection: $expense,
                                       accounts: model.bookCurrencyAccounts.filter { $0.classification.type == .expense }, model: model)
            }
        }
    }

    private func holdingPicker(_ title: String, selection: Binding<UUID?>) -> some View {
        Picker(title, selection: selection) {
            Text("Choose").tag(nil as UUID?)
            ForEach(model.planning.holdings) { holding in
                Text("\(holding.security.symbol) · \(holding.broker)").tag(Optional(holding.id))
            }
        }
    }

    private func save() async throws {
        guard let id = holding, let holding = model.planning.holdings.first(where: { $0.id == id }) else { throw PlanningError.unknownRecord }
        let day = try WorkspaceDates.day(date)
        if mode == .quote {
            let price = try WorkspaceAmount.rate(gross)
            try await model.savePlan(.quote(InvestmentQuote(security: holding.security.id, date: day, price: price)))
            dismiss()
        } else {
            let activity = try WorkspaceActivity(date: day, event: event(for: holding))
            pending = activity
            try await record(activity)
        }
    }

    private func record(_ activity: WorkspaceActivity) async throws {
        try await model.recordActivity(activity)
        dismiss()
    }

    private func event(for holding: InvestmentHolding) throws -> WorkspaceActivity.Event {
        switch mode {
        case .split:
            guard let new = Int(units), let old = Int(ratio) else { throw PlanningError.invalidAmount }
            return .split(holding.security.id, new, old)
        case .transfer:
            guard let destination else { throw PlanningError.invalidAccount }
            return try .transfer(holding.id, destination, WorkspaceAmount.rate(units))
        case .quote:
            throw PlanningError.invalidPlan
        case .buy, .sell, .dividend:
            guard let cash else { throw PlanningError.invalidAccount }
            let amount = try WorkspaceAmount.parse(gross, currency: model.currency)
            let costs = try WorkspaceAmount.parse(fee.isEmpty ? "0" : fee, currency: model.currency)
            if mode == .buy { return try .buy(holding.id, WorkspaceAmount.rate(units), amount, costs, cash) }
            guard let income else { throw PlanningError.invalidAccount }
            if mode == .sell { return try .sell(holding.id, WorkspaceAmount.rate(units), amount, costs, cash, income) }
            guard let expense else { throw PlanningError.invalidAccount }
            return .dividend(holding.id, amount, costs, cash, income, expense)
        }
    }

    private enum Mode: String, CaseIterable, Identifiable {
        case buy = "Buy", sell = "Sell", dividend = "Dividend", split = "Stock Split", transfer = "Transfer", quote = "Manual Quote"
        var id: Self { self }
    }
}
