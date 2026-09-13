import DuoBookPersistence
import FinancialCore
import FinancialReporting
import LedgerDomain
import SwiftUI

struct WorkspaceView: View {
    let model: LedgerWorkspaceModel
    let access: LedgerAccess
    @State private var ready = false
    @State private var failure: String?
    @State private var currency = Currency.usd
    @State private var showingSettings = false
    @State private var tab: WorkspaceTab = .home

    var body: some View {
        ZStack {
            if let failure {
                ContentUnavailableView {
                    Label("Ledger unavailable", systemImage: "externaldrive.badge.exclamationmark")
                } description: {
                    Text(failure)
                } actions: {
                    Button("Try Again") { Task { await load() } }
                    Button("Settings") { showingSettings = true }
                }
            } else if !ready {
                ProgressView("Opening ledger")
            } else if model.book == nil {
                welcome
            } else {
                TabView(selection: $tab) {
                    Tab("Home", systemImage: "house", value: WorkspaceTab.home) {
                        NavigationStack {
                            home
                                .navigationTitle("DuoBook")
                                .toolbar { settingsButton }
                        }
                    }
                    Tab("Accounts", systemImage: "wallet.bifold", value: WorkspaceTab.accounts) {
                        NavigationStack { WorkspaceAccountsView(model: model) }
                    }
                    Tab("Transactions", systemImage: "list.bullet.rectangle", value: WorkspaceTab.transactions) {
                        NavigationStack { WorkspaceTransactionsView(model: model) }
                    }
                    Tab("Reports", systemImage: "chart.bar.xaxis", value: WorkspaceTab.reports) {
                        NavigationStack { WorkspaceReportsView(model: model) }
                    }
                    Tab("Planning", systemImage: "calendar", value: WorkspaceTab.planning) {
                        NavigationStack { WorkspacePlanningView(model: model) }
                    }
                }
            }
        }
        .task { await load() }
        .fullScreenCover(isPresented: $showingSettings) { WorkspaceSettings(model: model, access: access) }
        .environment(\.timeZone, .gmt)
    }

    private var welcome: some View {
        Form {
            Section {
                Picker("Book currency", selection: $currency) {
                    Text("US Dollar (USD)").tag(Currency.usd)
                    Text("New Taiwan Dollar (TWD)").tag(Currency.twd)
                }
                WorkspaceActionButton("Create Ledger", id: "workspace.create") { try await model.create(currency: currency) }
            } header: {
                Text("New local ledger")
            } footer: {
                Text("The book uses one currency and Gregorian dates in UTC.")
            }
        }
        .safeAreaInset(edge: .top) {
            HStack {
                Text("Welcome to DuoBook")
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                settingsButton
            }
            .padding()
            .background(Color(uiColor: .systemGroupedBackground))
        }
    }

    private var settingsButton: some View {
        Button { showingSettings = true } label: { Label("Settings", systemImage: "gearshape") }
            .accessibilityIdentifier("workspace.settings")
    }

    private var home: some View {
        List {
            if let result = Result(catching: { try model.reports().balanceSheet(through: WorkspaceDates.day(.now)) }).success {
                Section("As of today") {
                    MoneyRow(String(localized: "Total assets"), result.assets)
                    MoneyRow(String(localized: "Total liabilities"), result.liabilities)
                    MoneyRow(String(localized: "Net worth"), result.equity)
                }
            } else {
                Text("Today’s balances are unavailable. See Reports for details.")
            }
            Section("Ledger") {
                Button("View accounts") { tab = .accounts }
                Button("Add or review transactions") { tab = .transactions }
                Button("View reports") { tab = .reports }
            }
        }
    }

    private func load() async {
        failure = nil
        do {
            try await model.open()
            ready = true
        } catch {
            failure = workspaceMessage(error)
        }
    }
}

private enum WorkspaceTab: Hashable { case home, accounts, transactions, reports, planning }

struct WorkspaceActionButton: View {
    let title: LocalizedStringKey
    var id: String = ""
    var action: () async throws -> Void
    @State private var busy = false
    @State private var failure: String?

    init(_ title: LocalizedStringKey, id: String = "", action: @escaping () async throws -> Void) {
        self.title = title
        self.id = id
        self.action = action
    }

    var body: some View {
        Button {
            busy = true
            Task {
                defer { busy = false }
                do { try await action() } catch { failure = workspaceMessage(error) }
            }
        } label: {
            if busy { ProgressView().accessibilityLabel(Text(title)) } else { Text(title) }
        }
        .disabled(busy)
        .accessibilityIdentifier(id)
        .alert("Action could not be completed", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: {
            Text(failure ?? "")
        }
    }
}

struct MoneyRow: View {
    let title: String
    let amount: Money

    init(_ title: String, _ amount: Money) {
        self.title = title
        self.amount = amount
    }

    var body: some View {
        LabeledContent(title) {
            Text(amount.display).monospacedDigit()
        }
    }
}

extension Money {
    var display: String { majorUnits.formatted(.currency(code: currency.rawValue)) }
}

enum WorkspaceDates {
    static func day(_ instant: Date) throws -> AccountingDate { try AccountingDate(instant: instant, ledgerTimeZone: .gmt) }

    static func instant(_ day: AccountingDate) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day))
    }

    static func label(_ day: AccountingDate) -> String {
        let format = IntegerFormatStyle<Int>.number.grouping(.never).precision(.integerLength(2))
        return "\(day.year)-\(day.month.formatted(format))-\(day.day.formatted(format))"
    }
}

func workspaceMessage(_ error: any Error) -> String {
    switch error {
    case JournalEntryValidationError.unbalanced:
        String(localized: "Debit and credit totals must match.")
    case JournalEntryValidationError.tooFewDistinctAccounts:
        String(localized: "Use at least two different posting accounts.")
    case MoneyError.unsupportedPrecision:
        String(localized: "The amount contains more decimal places than this currency supports.")
    case MoneyError.overflow, JournalEntryValidationError.totalOverflow:
        String(localized: "The amount or total is too large.")
    case PostingValidationError.nonpositiveBaseAmount, PostingValidationError.nonpositiveOriginalAmount:
        String(localized: "Every posting amount must be greater than zero.")
    case PostingValidationError.invalidCashAllocation:
        String(localized: "The cash portion must be between zero and the amount on that line.")
    case FinancialReportError.ambiguousCashFlow:
        String(localized: "Enter the cash portion on each noncash line to explain the net cash movement.")
    case FinancialReportError.unclassifiedCashFlow:
        String(localized: "Choose a cash flow activity for noncash asset or liability lines that affect cash.")
    case FinancialReportError.cashAllocationMismatch:
        String(localized: "The cash portions must reconcile to the cash postings.")
    case LedgerStorageError.draftChanged:
        String(localized: "This saved draft changed. Reopen it before posting.")
    case LedgerStorageError.invalidAccountName:
        String(localized: "Enter an account name.")
    case AccountingDateError.invalidPeriod:
        String(localized: "The start date must be on or before the end date.")
    default:
        (error as? LocalizedError)?.errorDescription.map { String(localized: String.LocalizationValue($0)) }
            ?? String(localized: "DuoBook could not complete this operation.")
    }
}

private extension Result {
    var success: Success? { try? get() }
}
