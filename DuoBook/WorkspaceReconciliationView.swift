import DuoBookApplication
import FinancialCore
import Foundation
import LedgerDomain
import SwiftUI
import UniformTypeIdentifiers

struct WorkspaceReconciliationView: View {
    let model: LedgerWorkspaceModel
    @State private var account: AccountID?
    @State private var start = Date()
    @State private var end = Date()
    @State private var opening = ""
    @State private var closing = ""
    @State private var selected: Set<PostingID> = []
    @State private var reopen: UUID?
    @State private var failure: String?
    @State private var viewPage = 0

    var body: some View {
        Form {
            Section("Statement") {
                Picker("Account", selection: $account) {
                    Text("Choose").tag(nil as AccountID?)
                    ForEach(eligibleAccounts, id: \.id) { Text(model.name($0.id)).tag(Optional($0.id)) }
                }
                DatePicker("First day", selection: $start, displayedComponents: .date)
                DatePicker("Last day", selection: $end, displayedComponents: .date)
                TextField("Opening balance", text: $opening).keyboardType(.numbersAndPunctuation)
                TextField("Closing balance", text: $closing).keyboardType(.numbersAndPunctuation)
                if let difference {
                    LabeledContent("Unexplained difference", value: "\(difference.majorUnits.formatted()) \(difference.currency.rawValue)")
                }
                WorkspaceActionButton("Complete Reconciliation") {
                    guard let statement else { throw PortabilityError.invalidHistory }
                    try await model.reconcile(statement)
                    selected.removeAll()
                    opening = ""
                    closing = ""
                }.disabled(difference?.minorUnits != 0)
            }
            Section("Statement postings") {
                ForEach(lines.dropFirst(viewPage * 100).prefix(100), id: \.posting.id) { line in
                    Toggle(isOn: Binding(get: { selected.contains(line.posting.id) }, set: { included in
                        if included { selected.insert(line.posting.id) } else { selected.remove(line.posting.id) }
                    })) {
                        let value = line.posting.originalAmount
                        Text("\(line.entry.memo.isEmpty ? "Journal posting" : line.entry.memo) · \(value.majorUnits.formatted()) \(value.currency.rawValue) \(line.posting.side.localizedTitle)")
                        Text("\(WorkspaceDates.label(line.entry.effectiveDate)) · \(model.portability.status(of: line.posting.id).localizedTitle)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .disabled(model.portability.status(of: line.posting.id) == .reconciled)
                }
                HStack {
                    Button("Previous") { viewPage -= 1 }.disabled(viewPage == 0)
                    Spacer()
                    Button("Next") { viewPage += 1 }.disabled((viewPage + 1) * 100 >= lines.count)
                }.buttonStyle(.borderless)
            }
            Section("Statement history") {
                ForEach(model.portability.reconciliations.reversed()) { statement in
                    VStack(alignment: .leading) {
                        Text(model.name(statement.account))
                        Text("\(WorkspaceDates.label(statement.start)) – \(WorkspaceDates.label(statement.end))")
                        if statement.reopenedAt != nil {
                            Text("Reopened").foregroundStyle(.secondary)
                        } else {
                            Button("Reopen Reconciliation") { reopen = statement.id }
                        }
                    }
                }
            }
        }
        .environment(\.timeZone, .gmt)
        .onChange(of: account) { resetSelection() }
        .onChange(of: start) { resetSelection() }
        .onChange(of: end) { resetSelection() }
        .confirmationDialog("Reopen this statement?", isPresented: Binding(get: { reopen != nil }, set: { if !$0 { reopen = nil } }),
                            titleVisibility: .visible, presenting: reopen) { id in
            Button("Reopen Statement") {
                Task {
                    do { try await model.reopenReconciliation(id) } catch { failure = workspaceMessage(error) }
                }
            }
        } message: { _ in
            Text("DuoBook will keep this reconciliation in history and unlock its postings for correction.")
        }
        .alert("Reconciliation", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: { Text(failure ?? "") }
    }

    private var eligibleAccounts: [LedgerAccount] {
        model.postingAccounts.filter { $0.classification.type == .asset || $0.classification.type == .liability }
    }

    private var period: AccountingPeriod? {
        try? AccountingPeriod(start: WorkspaceDates.day(start), end: WorkspaceDates.day(end))
    }

    private var statement: StatementReconciliation? {
        guard let account, let period,
              let record = eligibleAccounts.first(where: { $0.id == account }) else { return nil }
        let currency = record.currency ?? model.currency
        let format: ImportNumberFormat = Locale.current.decimalSeparator == "," ? .decimalComma : .decimalPoint
        guard let opening = try? format.parse(opening, currency: currency),
              let closing = try? format.parse(closing, currency: currency) else { return nil }
        return StatementReconciliation(account: account, start: period.start, end: period.end, opening: opening,
                                       closing: closing, postings: selected.sorted { $0.rawValue.uuidString < $1.rawValue.uuidString })
    }

    private var difference: Money? {
        guard let statement, let book = model.book else { return nil }
        return try? statement.difference(in: book.snapshot, chart: book.chart)
    }

    private var lines: [(entry: LedgerDomain.JournalEntry, posting: Posting)] {
        guard let period, let account, let book = model.book else { return [] }
        return book.snapshot.activityEntries.filter { period.contains($0.effectiveDate) }
            .flatMap { entry in entry.postings.filter { $0.accountID == account }.map { (entry, $0) } }
    }

    private func resetSelection() {
        selected.removeAll()
        viewPage = 0
    }
}

enum WorkspaceReportFormat: String, CaseIterable, Sendable {
    case pdf, csv, json

    var type: UTType {
        switch self {
        case .pdf: .pdf
        case .csv: .commaSeparatedText
        case .json: .json
        }
    }
}

struct WorkspaceReportExportView: View {
    let onExport: (AccountingPeriod, WorkspaceReportFormat) async throws -> Void
    @State private var format: WorkspaceReportFormat = .pdf
    @State private var start = Date()
    @State private var end = Date()

    var body: some View {
        Form {
            Section {
                DatePicker("First day", selection: $start, displayedComponents: .date)
                DatePicker("Last day", selection: $end, displayedComponents: .date)
                Picker("Format", selection: $format) {
                    ForEach(WorkspaceReportFormat.allCases, id: \.self) { Text($0.rawValue.uppercased()).tag($0) }
                }
                WorkspaceActionButton("Authenticate and Export \(format.rawValue.uppercased())") {
                    let period = try AccountingPeriod(start: WorkspaceDates.day(start), end: WorkspaceDates.day(end))
                    try await onExport(period, format)
                }
            } header: {
                Text("Statement dates")
            } footer: {
                Text("Includes the balance sheet, income statement, cash flow statement, and trial balance. Anyone with the file can read it.")
            }
        }
        .environment(\.timeZone, .gmt)
    }
}

struct WorkspaceSecurityReconciliationView: View {
    let model: LedgerWorkspaceModel
    @State private var holding: UUID?
    @State private var date = Date()
    @State private var quantity = ""
    @State private var cost = ""
    @State private var explanation = ""
    @State private var reopening: UUID?
    @State private var failure: String?

    var body: some View {
        Form {
            Section {
                Picker("Holding", selection: $holding) {
                    Text("Choose").tag(nil as UUID?)
                    ForEach(model.planning.holdings) { holding in
                        Text("\(holding.security.symbol) · \(holding.broker)").tag(Optional(holding.id))
                    }
                }
                DatePicker("Statement date", selection: $date, displayedComponents: .date)
                if let position {
                    LabeledContent("Book quantity", value: position.quantity.formatted())
                    MoneyRow(String(localized: "Book carrying cost"), position.basis)
                }
                TextField("Statement quantity", text: $quantity).keyboardType(.decimalPad)
                TextField("Statement cost", text: $cost).keyboardType(.decimalPad)
                TextField("Reason for a cost difference", text: $explanation)
                if let difference { MoneyRow(String(localized: "Statement minus book cost"), difference) }
                WorkspaceActionButton("Complete Holding Reconciliation") {
                    guard let statement else { throw PortabilityError.invalidHistory }
                    try await model.reconcileSecurity(statement)
                    quantity = ""
                    cost = ""
                    explanation = ""
                }.disabled(difference == nil || (difference?.minorUnits != 0
                    && explanation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
            } header: {
                Text("Broker statement position")
            } footer: {
                Text("Quantities must agree. Explain any difference in cost method. Reconcile brokerage cash in Reconcile Statements.")
            }
            Section("Holding reconciliation history") {
                ForEach(model.portability.securityStatements.reversed()) { record in
                    VStack(alignment: .leading) {
                        let name = model.planning.holdings.first { $0.id == record.holding }?.security.symbol ?? "Holding"
                        Text("\(name) · \(WorkspaceDates.label(record.date))")
                        MoneyRow(String(localized: "Statement cost"), record.statementCost)
                        if let bookCost = record.bookCost { MoneyRow(String(localized: "Book cost at review"), bookCost) }
                        if !record.costExplanation.isEmpty { Text(record.costExplanation) }
                        if record.reopenedAt != nil {
                            Text("Reopened").foregroundStyle(.secondary)
                        } else {
                            Button("Reopen Holding Reconciliation") { reopening = record.id }
                        }
                    }
                }
            }
        }
        .environment(\.timeZone, .gmt)
        .confirmationDialog("Reopen the holding reconciliation?", isPresented: Binding(
            get: { reopening != nil }, set: { if !$0 { reopening = nil } }
        ), titleVisibility: .visible, presenting: reopening) { id in
            Button("Reopen Holding") {
                Task {
                    do { try await model.reopenSecurity(id) } catch { failure = workspaceMessage(error) }
                }
            }
        } message: { _ in
            Text("The review stays in history. Changes to the position on the statement date can then be recorded.")
        }
        .alert("Holding Reconciliation", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: { Text(failure ?? "") }
    }

    private var position: InvestmentPosition? {
        guard let holding, let day = try? WorkspaceDates.day(date) else { return nil }
        return try? model.planning.investments(through: day, currency: model.currency).first { $0.id == holding }
    }

    private var statement: SecurityReconciliation? {
        guard let holding, let day = try? WorkspaceDates.day(date),
              let count = try? WorkspaceAmount.rate(quantity, allowZero: true),
              let amount = try? WorkspaceAmount.parse(cost, currency: model.currency) else { return nil }
        return SecurityReconciliation(holding: holding, date: day, quantity: count, statementCost: amount,
                                      costExplanation: explanation)
    }

    private var difference: Money? {
        guard let position, let statement else { return nil }
        return try? statement.compare(to: position)
    }
}

private extension StatementPostingStatus {
    var localizedTitle: String {
        switch self {
        case .uncleared: String(localized: "Uncleared")
        case .cleared: String(localized: "Cleared")
        case .reconciled: String(localized: "Reconciled")
        }
    }
}
