import Charts
import FinancialCore
import FinancialReporting
import LedgerDomain
import SwiftUI

struct WorkspaceReportsView: View {
    let model: LedgerWorkspaceModel

    var body: some View {
        List {
            ForEach(WorkspaceReport.allCases) { report in
                NavigationLink(report.title) { WorkspaceReportDetail(model: model, report: report) }
                    .accessibilityIdentifier(report.accessibilityID)
            }
            if let foreign = model.foreignCurrency {
                NavigationLink("Foreign Exchange") { WorkspaceForeignExchangeReport(model: model, currency: foreign) }
            }
        }
        .navigationTitle("Reports")
    }
}

private enum WorkspaceReport: String, CaseIterable, Identifiable {
    case balanceSheet = "Balance Sheet"
    case incomeStatement = "Income Statement"
    case cashFlow = "Cash Flow Statement"
    case trialBalance = "Trial Balance"

    var id: Self { self }
    var title: LocalizedStringKey { LocalizedStringKey(rawValue) }
    var hasPeriod: Bool { self == .incomeStatement || self == .cashFlow }
    var accessibilityID: String {
        switch self {
        case .balanceSheet: "report.balanceSheet"
        case .incomeStatement: "report.incomeStatement"
        case .cashFlow: "report.cashFlow"
        case .trialBalance: "report.trialBalance"
        }
    }
}

private struct WorkspaceReportDetail: View {
    let model: LedgerWorkspaceModel
    let report: WorkspaceReport
    @State private var end = Date.now
    @State private var start: Date = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar.dateInterval(of: .month, for: .now)?.start ?? .now
    }()

    var body: some View {
        List {
            Section {
                if report.hasPeriod { DatePicker("From", selection: $start, displayedComponents: .date) }
                DatePicker("Through", selection: $end, displayedComponents: .date)
            }
            switch Result(catching: result) {
            case .success(let result):
                statement(result)
            case .failure(let error):
                ContentUnavailableView("Report Unavailable", systemImage: "exclamationmark.circle",
                                       description: Text(workspaceMessage(error)))
            }
        }
        .navigationTitle(report.title)
    }

    private func result() throws -> WorkspaceReportResult {
        let reports = try model.reports()
        let through = try WorkspaceDates.day(end)
        switch report {
        case .balanceSheet:
            return try .balance(reports.balanceSheet(through: through))
        case .incomeStatement:
            return try .income(reports.incomeStatement(in: AccountingPeriod(start: WorkspaceDates.day(start), end: through)))
        case .cashFlow:
            return try .cash(reports.cashFlowStatement(in: AccountingPeriod(start: WorkspaceDates.day(start), end: through), fxQuotes: []))
        case .trialBalance:
            return try .trial(reports.trialBalance(through: through))
        }
    }

    @ViewBuilder
    private func statement(_ result: WorkspaceReportResult) -> some View {
        switch result {
        case .balance(let report):
            Section("Financial position") {
                MoneyRow(String(localized: "Total assets"), report.assets)
                    .accessibilityIdentifier("report.totalAssets")
                MoneyRow(String(localized: "Total liabilities"), report.liabilities)
                MoneyRow(String(localized: "Total equity"), report.equity)
                MoneyRow(String(localized: "Posted equity"), report.postedEquity)
                MoneyRow(String(localized: "Prior earnings"), report.priorEarnings)
                MoneyRow(String(localized: "Current earnings"), report.currentEarnings)
            }
            accountRows(report.accounts, types: [.asset, .liability, .equity], end: report.through)
        case .income(let report):
            Section("Earnings") {
                MoneyRow(String(localized: "Income"), report.income)
                MoneyRow(String(localized: "Expenses"), report.expenses)
                MoneyRow(String(localized: "Net income"), report.netIncome)
                if report.income.minorUnits != 0 || report.expenses.minorUnits != 0 {
                    Chart {
                        BarMark(x: .value("Category", "Income"), y: .value("Amount", report.income.minorUnits))
                            .accessibilityLabel("Income").accessibilityValue(report.income.display)
                        BarMark(x: .value("Category", "Expenses"), y: .value("Amount", report.expenses.minorUnits))
                            .accessibilityLabel("Expenses").accessibilityValue(report.expenses.display)
                    }
                    .chartYAxis(.hidden)
                    .frame(minHeight: 120)
                }
            }
            accountRows(report.accounts, types: [.income, .expense], start: report.period.start, end: report.period.end)
        case .cash(let report):
            Section("Cash movement") {
                MoneyRow(String(localized: "Beginning cash"), report.beginningCash)
                MoneyRow(String(localized: "Operating activities"), report.operating.net)
                MoneyRow(String(localized: "Investing activities"), report.investing.net)
                MoneyRow(String(localized: "Financing activities"), report.financing.net)
                if report.currencyEffect.minorUnits != 0 { MoneyRow(String(localized: "Currency effect on cash"), report.currencyEffect) }
                MoneyRow(String(localized: "Net change"), report.netChange)
                MoneyRow(String(localized: "Ending cash"), report.endingCash)
            }
            if !report.noncashActivities.isEmpty {
                Section("Noncash activity") {
                    ForEach(report.noncashActivities, id: \.postingID) { line in
                        if let entry = model.book?.snapshot.entries.first(where: { $0.id == line.entryID }) {
                            NavigationLink {
                                WorkspaceEntryDetail(model: model, entry: entry)
                            } label: {
                                MoneyRow(entry.workspaceTitle, line.amount)
                            }
                        }
                    }
                }
            }
        case .trial(let report):
            Section("Totals") {
                MoneyRow(String(localized: "Debits"), report.totalDebits)
                MoneyRow(String(localized: "Credits"), report.totalCredits)
            }
            Section("Accounts") {
                ForEach(report.rows.filter { $0.debit.minorUnits != 0 || $0.credit.minorUnits != 0 }, id: \.accountID) { row in
                    if let account = model.postingAccounts.first(where: { $0.id == row.accountID }) {
                        NavigationLink {
                            WorkspaceTransactionsView(model: model, account: account.id, end: report.through)
                        } label: {
                            VStack(alignment: .leading) {
                                Text(model.name(row.accountID))
                                MoneyRow(row.debit.minorUnits > 0 ? String(localized: "Debit") : String(localized: "Credit"), row.debit.minorUnits > 0 ? row.debit : row.credit)
                            }
                        }
                    }
                }
            }
        }
    }

    private func accountRows(_ balances: BalanceAggregation, types: Set<LedgerDomain.AccountType>,
                             start: AccountingDate? = nil, end: AccountingDate) -> some View {
        Section("Accounts") {
            ForEach(model.postingAccounts.filter { types.contains($0.classification.type) }, id: \.id) { account in
                if let amount = balances.normalBalances[account.id], amount.minorUnits != 0 {
                    NavigationLink {
                        WorkspaceTransactionsView(model: model, account: account.id, start: start, end: end)
                    } label: {
                        MoneyRow(model.name(account.id), amount)
                    }
                }
            }
        }
    }
}

private enum WorkspaceReportResult {
    case balance(BalanceSheet)
    case income(IncomeStatement)
    case cash(CashFlowStatement)
    case trial(TrialBalance)
}

private struct WorkspaceForeignExchangeReport: View {
    let model: LedgerWorkspaceModel
    let currency: Currency
    @State private var end = Date.now
    @State private var start: Date = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar.dateInterval(of: .month, for: .now)?.start ?? .now
    }()
    @State private var quoteDate = Date.now
    @State private var quote = ""

    var body: some View {
        List {
            Section("Period") {
                DatePicker("From", selection: $start, displayedComponents: .date)
                DatePicker("Through", selection: $end, displayedComponents: .date)
            }
            switch Result(catching: result) {
            case .success(let report):
                Section("Exchange gains and losses") {
                    MoneyRow(String(localized: "Realized"), report.fx.realized)
                    MoneyRow(String(localized: "Change in valuation"), report.fx.unrealizedChange)
                    MoneyRow(String(localized: "Total exchange gain or loss"), report.fx.net)
                    MoneyRow(String(localized: "Net income including FX valuation"), report.netIncome)
                }
                if !report.fx.closing.positions.isEmpty {
                    Section("Foreign balances at close") {
                        ForEach(report.fx.closing.positions) { position in
                            VStack(alignment: .leading) {
                                MoneyRow(model.name(position.id), position.native)
                                MoneyRow(String(localized: "Carrying amount"), position.carrying)
                                MoneyRow(String(localized: "At the selected rate"), position.market)
                                Text(position.usesEarlierQuote
                                     ? "Earlier rate from \(WorkspaceDates.label(position.quoteDate))"
                                     : "Rate from \(WorkspaceDates.label(position.quoteDate))")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            case .failure(let error):
                if case FinancialReportError.missingFXQuote(let missing) = error {
                    Text("A dated \(missing.rawValue) rate is required for this valuation.")
                } else {
                    Text(workspaceMessage(error))
                }
            }
            Section {
                DatePicker("Rate date", selection: $quoteDate, displayedComponents: .date)
                TextField("\(model.currency.rawValue) per \(currency.rawValue)", text: $quote).keyboardType(.decimalPad)
                WorkspaceActionButton("Save Offline Rate") {
                    let rate = try ExchangeRate(source: currency, destination: model.currency,
                                                destinationUnitsPerSourceUnit: WorkspaceAmount.rate(quote))
                    try await model.saveQuote(FXQuote(date: WorkspaceDates.day(quoteDate), rate: rate))
                    quote = ""
                }
                .disabled(quote.isEmpty)
            } header: {
                Text("Manual Rate")
            } footer: {
                Text("Reports use the latest available rate on or before each reporting date. Manual rates take precedence on the same day.")
            }
        }
        .navigationTitle("Foreign Exchange")
    }

    private func result() throws -> (fx: ForeignExchangeReport, netIncome: Money) {
        let period = try AccountingPeriod(start: WorkspaceDates.day(start), end: WorkspaceDates.day(end))
        let reports = try model.reports()
        let fx = try reports.foreignExchange(in: period)
        let historical = try reports.incomeStatement(in: period).netIncome
        return try (fx, historical.adding(fx.unrealizedChange))
    }
}
