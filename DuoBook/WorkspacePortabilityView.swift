import DuoBookApplication
import DuoBookPersistence
import FinancialCore
import Foundation
import LedgerDomain
import SwiftUI
import UniformTypeIdentifiers

struct WorkspaceImportView: View {
    let model: LedgerWorkspaceModel
    @State private var source: URL?
    @State private var columns: [String] = []
    @State private var choosing = false
    @State private var review: UUID?
    @State private var profileID = UUID()
    @State private var name = ""
    @State private var delimiter: ImportDelimiter = .comma
    @State private var encoding: ImportEncoding = .unicode
    @State private var dateFormat: ImportDateFormat = .yearMonthDay
    @State private var numberFormat: ImportNumberFormat = .decimalPoint
    @State private var dateColumn = ""
    @State private var amountColumn = ""
    @State private var memoColumn = ""
    @State private var identityColumn = ""
    @State private var positiveIsIncrease = true
    @State private var cashFlow: CashFlowActivity?
    @State private var rules: [ImportRule] = []
    @State private var account: AccountID?
    @State private var inflow: AccountID?
    @State private var outflow: AccountID?
    @State private var error: String?

    private struct SourceInspection: Equatable, Sendable {
        let url: URL?
        let delimiter: ImportDelimiter
        let encoding: ImportEncoding
    }

    var body: some View {
        Group {
            if let review, let session = model.portability.sessions.first(where: { $0.id == review }) {
                WorkspaceImportReview(model: model, session: session) { self.review = nil }
                    .id(review)
            } else {
                Form {
                    Section("Source file") {
                        Button("Choose CSV or TSV") { choosing = true }
                        if let source { Text(source.lastPathComponent) }
                        if !model.portability.profiles.isEmpty {
                            Menu("Use Saved Mapping") {
                                ForEach(model.portability.profiles) { profile in
                                    Button(profile.name) { use(profile) }
                                }
                            }
                        }
                    }
                    if source != nil {
                        mapping
                        ruleEditor
                    }
                    Section("Import history") {
                        ForEach(model.portability.sessions.reversed()) { session in
                            Button {
                                review = session.id
                            } label: {
                                LabeledContent(session.source, value: "\(session.decisions.count)/\(session.rows.count) reviewed")
                            }
                        }
                    }
                }
            }
        }
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.commaSeparatedText, .tabSeparatedText, .plainText]) { result in
            do {
                let url = try result.get()
                columns = []
                source = url
                if url.pathExtension.lowercased() == "tsv" { delimiter = .tab }
                if name.isEmpty { name = url.deletingPathExtension().lastPathComponent }
            } catch { self.error = workspaceMessage(error) }
        }
        .task(id: SourceInspection(url: source, delimiter: delimiter, encoding: encoding)) {
            await inspect(SourceInspection(url: source, delimiter: delimiter, encoding: encoding))
        }
        .alert("Import", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK") { error = nil }
        } message: {
            Text(error ?? "")
        }
    }

    private var mapping: some View {
        Section {
            TextField("Mapping name", text: $name)
            Picker("Delimiter", selection: $delimiter) {
                Text("Comma").tag(ImportDelimiter.comma)
                Text("Tab").tag(ImportDelimiter.tab)
                Text("Semicolon").tag(ImportDelimiter.semicolon)
            }
            Picker("Encoding", selection: $encoding) {
                Text("Auto Unicode").tag(ImportEncoding.unicode)
                Text("Windows-1252").tag(ImportEncoding.windows1252)
            }
            columnPicker("Date column", selection: $dateColumn, optional: false)
            columnPicker("Signed amount column", selection: $amountColumn, optional: false)
            columnPicker("Description column", selection: $memoColumn)
            columnPicker("Source ID column", selection: $identityColumn)
            Picker("Date format", selection: $dateFormat) {
                ForEach(ImportDateFormat.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            Picker("Number format", selection: $numberFormat) {
                Text("1,234.50").tag(ImportNumberFormat.decimalPoint)
                Text("1.234,50").tag(ImportNumberFormat.decimalComma)
            }
            Toggle("Positive amounts increase the account", isOn: $positiveIsIncrease)
            accountPicker("Statement account", selection: $account)
            accountPicker("Offset for increases", selection: $inflow)
            accountPicker("Offset for decreases", selection: $outflow)
            Picker("Cash flow category", selection: $cashFlow) {
                Text("Use report defaults").tag(nil as CashFlowActivity?)
                ForEach(CashFlowActivity.allCases, id: \.self) { Text($0.localizedTitle).tag(Optional($0)) }
            }
            WorkspaceActionButton("Stage for Review") {
                guard let source, let account, let inflow, let outflow else { throw PortabilityError.invalidMapping }
                let profile = ImportProfile(id: profileID, name: name, delimiter: delimiter, dateColumn: dateColumn,
                                            amountColumn: amountColumn, memoColumn: memoColumn.isEmpty ? nil : memoColumn,
                                            identityColumn: identityColumn.isEmpty ? nil : identityColumn,
                                            encoding: encoding, dateFormat: dateFormat, numberFormat: numberFormat,
                                            positiveIsInflow: positiveIsIncrease, cashFlow: cashFlow,
                                            account: account, inflowAccount: inflow, outflowAccount: outflow, rules: rules)
                review = try await model.stageImport(from: source, profile: profile)
                self.source = nil
            }
            .disabled(!columns.contains(dateColumn) || !columns.contains(amountColumn) || account == nil || inflow == nil || outflow == nil)
        } header: {
            Text("Column mapping")
        } footer: {
            Text("DuoBook saves this mapping when you stage the file. Posting requires explicit approval after review.")
        }
    }

    private var ruleEditor: some View {
        Section {
            ForEach($rules) { $rule in
                VStack(alignment: .leading) {
                    TextField("Description contains", text: $rule.descriptionContains)
                    TextField("Merchant alias (optional)", text: $rule.merchant)
                    accountPicker("Override offset (optional)", selection: $rule.offset)
                    HStack {
                        Button("Move Up", systemImage: "arrow.up") {
                            if let index = rules.firstIndex(where: { $0.id == rule.id }), index > 0 {
                                rules.swapAt(index - 1, index)
                            }
                        }.disabled(rules.first?.id == rule.id)
                        Button("Remove Rule", role: .destructive) {
                            let id = rule.id
                            rules.removeAll { $0.id == id }
                        }
                    }.buttonStyle(.borderless)
                }
            }
            Button("Add Categorization Rule") { rules.append(ImportRule()) }.disabled(rules.count >= 25)
        } header: {
            Text("Mapping rules")
        } footer: {
            Text("The first matching rule supplies the merchant alias or offset account. DuoBook keeps each original description.")
        }
    }

    private func columnPicker(_ title: String, selection: Binding<String>, optional: Bool = true) -> some View {
        Picker(title, selection: selection) {
            Text(optional ? "None" : "Choose").tag("")
            if !selection.wrappedValue.isEmpty, !columns.contains(selection.wrappedValue) {
                Text("Missing: \(selection.wrappedValue)").tag(selection.wrappedValue)
            }
            ForEach(columns, id: \.self) { Text($0).tag($0) }
        }
    }

    private func accountPicker(_ title: String, selection: Binding<AccountID?>) -> some View {
        Picker(title, selection: selection) {
            Text("Choose").tag(nil as AccountID?)
            ForEach(model.bookCurrencyAccounts, id: \.id) { Text(model.name($0.id)).tag(Optional($0.id)) }
        }
    }

    private func inspect(_ selection: SourceInspection) async {
        columns = []
        guard let url = selection.url else { return }
        let headings = try? await Task.detached {
            try DelimitedImport.columns(in: url, delimiter: selection.delimiter, encoding: selection.encoding)
        }.value
        guard !Task.isCancelled else { return }
        columns = headings ?? []
        if columns.isEmpty { error = "The headings could not be read. Check the delimiter and encoding." }
    }

    private func use(_ profile: ImportProfile) {
        profileID = profile.id
        name = profile.name
        delimiter = profile.delimiter
        encoding = profile.encoding
        dateColumn = profile.dateColumn
        amountColumn = profile.amountColumn
        memoColumn = profile.memoColumn ?? ""
        identityColumn = profile.identityColumn ?? ""
        dateFormat = profile.dateFormat
        numberFormat = profile.numberFormat
        positiveIsIncrease = profile.positiveIsInflow
        cashFlow = profile.cashFlow
        rules = profile.rules
        account = profile.account
        inflow = profile.inflowAccount
        outflow = profile.outflowAccount
    }
}

private struct WorkspaceImportReview: View {
    let model: LedgerWorkspaceModel
    let session: ImportSession
    let onBack: () -> Void
    @State private var choices: [UUID: ImportDecision] = [:]
    @State private var page = 0
    private enum Confirmation {
        case apply, reverse(ImportRow)

        var title: String {
            switch self {
            case .apply: "Apply the selected import decisions?"
            case .reverse: "Reverse the imported posting today?"
            }
        }
    }

    @State private var confirmation: Confirmation?
    @State private var failure: String?
    private let pageSize = 50

    var body: some View {
        Form {
            Section {
                Button("Import Files and History", systemImage: "chevron.left", action: onBack)
                LabeledContent("Source", value: session.source)
                LabeledContent("Reviewed", value: session.decisions.count.formatted())
                WorkspaceActionButton("Refresh Matches") {
                    try await model.reviewImport(session.id)
                    choices.removeAll()
                }
                Button("Select Valid Rows on This Page") {
                    for row in visibleRows where session.decisions[row.id] == nil && row.error == nil
                        && row.postingError == nil && !row.requiresReview {
                        choices[row.id] = .post
                    }
                }
                Button("Apply \(choices.count) Decisions") { confirmation = .apply }
                    .disabled(choices.isEmpty || choices.count > SwiftDataLedgerRepository.maximumImportBatch)
            } footer: {
                Text("Review possible duplicates individually. You can post a separate purchase, link an existing posting, or exclude a confirmed duplicate.")
            }
            Section("Source records") {
                ForEach(visibleRows) { row in
                    VStack(alignment: .leading) {
                        Text("Record \(row.number) · \(row.memo.isEmpty ? "Unnamed transaction" : row.memo)")
                        if let date = row.date, let movement = row.movement {
                            Text("\(WorkspaceDates.label(date)) · \(movement.majorUnits.formatted()) \(movement.currency.rawValue)")
                                .foregroundStyle(.secondary)
                        }
                        if let error = row.error {
                            Text(LocalizedStringKey(error)).foregroundStyle(.red)
                            Text(row.fields.joined(separator: " · ")).foregroundStyle(.secondary)
                        } else if let saved = session.decisions[row.id] {
                            Text(session.reversals[row.id] != nil ? "Reversed" : decisionLabel(saved)).foregroundStyle(.secondary)
                            if saved == .post, session.reversals[row.id] == nil {
                                Button("Reverse Imported Posting", role: .destructive) { confirmation = .reverse(row) }
                            }
                        } else {
                            if row.requiresReview { Text("Possible duplicate").foregroundStyle(.secondary) }
                            if let warning = row.postingError { Text(LocalizedStringKey(warning)).foregroundStyle(.secondary) }
                            Picker("Decision", selection: Binding<ImportDecision?>(get: { choices[row.id] }, set: { choices[row.id] = $0 })) {
                                Text("Leave pending").tag(nil as ImportDecision?)
                                if row.postingError == nil { Text("Post as new").tag(ImportDecision.post as ImportDecision?) }
                                if row.requiresReview { Text("Exclude duplicate").tag(ImportDecision.exclude as ImportDecision?) }
                                ForEach(row.matches, id: \.self) { id in
                                    Text(matchLabel(id)).tag(ImportDecision.link(id) as ImportDecision?)
                                }
                            }
                        }
                    }
                }
                HStack {
                    Button("Previous") { page -= 1 }.disabled(page == 0)
                    Spacer()
                    Button("Next") { page += 1 }.disabled((page + 1) * pageSize >= session.rows.count)
                }.buttonStyle(.borderless)
            }
        }
        .confirmationDialog(LocalizedStringKey(confirmation?.title ?? ""), isPresented: Binding(
            get: { confirmation != nil }, set: { if !$0 { confirmation = nil } }
        ), titleVisibility: .visible, presenting: confirmation) { action in
            switch action {
            case .apply:
                Button("Apply Batch") {
                    run {
                        try await model.applyImport(session.id, decisions: choices)
                        choices.removeAll()
                    }
                }
            case .reverse(let row):
                Button("Post Linked Reversal", role: .destructive) {
                    run {
                        let today = try WorkspaceDates.day(.now)
                        try await model.reverseImport(session.id, row: row.id, on: today)
                    }
                }
            }
        }
        .alert("Import Review", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: {
            Text(failure ?? "")
        }
    }

    private func run(_ action: @escaping () async throws -> Void) {
        Task {
            do { try await action() } catch { failure = workspaceMessage(error) }
        }
    }

    private var visibleRows: ArraySlice<ImportRow> {
        session.rows.dropFirst(page * pageSize).prefix(pageSize)
    }

    private func decisionLabel(_ decision: ImportDecision) -> String {
        switch decision {
        case .post: String(localized: "Posted")
        case .exclude: String(localized: "Duplicate excluded")
        case .link(let id): matchLabel(id)
        }
    }

    private func matchLabel(_ id: PostingID) -> String {
        let entry = model.book?.snapshot.entries.first { $0.postings.contains { $0.id == id } }
        let name = entry?.memo.isEmpty == false ? entry?.memo ?? "" : String(localized: "Existing transaction")
        let reference = id.rawValue.uuidString.prefix(8)
        let day = entry.map { WorkspaceDates.label($0.effectiveDate) } ?? ""
        return String(localized: "Link \(name) · \(day) · \(String(reference))")
    }
}
