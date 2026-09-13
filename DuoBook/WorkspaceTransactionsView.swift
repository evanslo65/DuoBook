import DuoBookPersistence
import FinancialCore
import LedgerDomain
import SwiftUI

struct WorkspaceTransactionsView: View {
    let model: LedgerWorkspaceModel
    let start: AccountingDate?
    let end: AccountingDate?
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var editor: WorkspaceEditor?
    @State private var search = ""
    @State private var filter: AccountID?

    init(model: LedgerWorkspaceModel, account: AccountID? = nil, start: AccountingDate? = nil, end: AccountingDate? = nil) {
        self.model = model
        self.start = start
        self.end = end
        _filter = State(initialValue: account)
    }

    var body: some View {
        List {
            if sizeClass == .regular {
                Section {
                    WorkspaceTransactionAccountPicker(accounts: model.postingAccounts, name: model.name, selection: $filter)
                }
            }
            if start == nil, end == nil, !model.drafts.isEmpty {
                Section("Saved drafts") {
                    ForEach(model.drafts) { draft in
                        Button(draft.memo.isEmpty ? "Untitled draft" : draft.memo) { editor = .draft(draft) }
                    }
                }
            }
            let entries = filteredEntries
            if entries.isEmpty {
                ContentUnavailableView("No Matching Transactions", systemImage: "list.bullet.rectangle")
            } else {
                let days = Dictionary(grouping: entries, by: \.effectiveDate)
                ForEach(days.keys.sorted(by: >), id: \.self) { day in
                    Section(WorkspaceDates.label(day)) {
                        ForEach(days[day] ?? []) { entry in
                            NavigationLink {
                                WorkspaceEntryDetail(model: model, entry: entry)
                            } label: {
                                MoneyRow(entry.workspaceTitle, entry.totalPerSide)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Transactions")
        .searchable(text: $search,
                    placement: sizeClass == .regular ? .navigationBarDrawer(displayMode: .always) : .automatic,
                    prompt: "Search memo or account")
        .toolbar {
            if sizeClass != .regular {
                Menu {
                    WorkspaceTransactionAccountPicker(accounts: model.postingAccounts, name: model.name, selection: $filter)
                } label: {
                    Label("Filter Accounts", systemImage: filter == nil ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill")
                }
            }
            Menu {
                ForEach(GuidedEntryKind.allCases) { kind in
                    Button(kind.localizedName) { editor = .guided(kind) }
                }
                if model.foreignCurrency != nil {
                    Button("Foreign Currency") { editor = .fx }
                }
                Button("Journal Entry") {
                    editor = .draft(JournalDraft(id: JournalDraftID(), ledgerID: model.ledgerID,
                                                 effectiveDate: try? WorkspaceDates.day(.now)))
                }
                .accessibilityIdentifier("entry.journal")
            } label: {
                Label("Add Transaction", systemImage: "plus")
            }
            .accessibilityIdentifier("transactions.add")
        }
        .sheet(item: $editor) { editor in
            switch editor {
            case .guided(let kind): WorkspaceGuidedForm(model: model, kind: kind)
            case .fx:
                if let currency = model.foreignCurrency { WorkspaceFXForm(model: model, currency: currency) }
            case .draft(let draft):
                WorkspaceJournalForm(model: model, draft: draft, saved: model.drafts.first { $0.id == draft.id })
            }
        }
    }

    private var filteredEntries: [LedgerDomain.JournalEntry] {
        ((try? model.reports().journal()) ?? []).reversed().filter { entry in
            if let start, entry.effectiveDate < start { return false }
            if let end, entry.effectiveDate > end { return false }
            let accounts = entry.postings.map(\.accountID)
            let matchesAccount = filter.map { accounts.contains($0) } ?? true
            return matchesAccount && (search.isEmpty || entry.workspaceTitle.localizedStandardContains(search)
                || accounts.contains { model.name($0).localizedStandardContains(search) })
        }
    }
}

private struct WorkspaceTransactionAccountPicker: View {
    let accounts: [LedgerAccount]
    let name: (AccountID) -> String
    @Binding var selection: AccountID?

    var body: some View {
        Picker("Account", selection: $selection) {
            Text("All Accounts").tag(nil as AccountID?)
            ForEach(accounts, id: \.id) { account in
                Text(name(account.id)).tag(Optional(account.id))
            }
        }
    }
}

private enum WorkspaceEditor: Identifiable {
    case guided(GuidedEntryKind)
    case fx
    case draft(JournalDraft)

    var id: String {
        switch self {
        case .guided(let kind): kind.rawValue
        case .fx: "Foreign Currency"
        case .draft(let draft): draft.id.rawValue.uuidString
        }
    }
}

struct WorkspaceEntryDetail: View {
    let model: LedgerWorkspaceModel
    let entry: LedgerDomain.JournalEntry
    @State private var editing = false
    @State private var confirmingUndo = false

    var body: some View {
        List {
            Section {
                LabeledContent("Date", value: WorkspaceDates.label(entry.effectiveDate))
                LabeledContent("Status", value: status)
                if let fx = entry.foreignExchange, let rate = fx.transaction.rate {
                    LabeledContent("\(model.currency.rawValue) per \(fx.transaction.amount.currency.rawValue)",
                                   value: rate.formatted(.number.grouping(.never).precision(.fractionLength(0...18))))
                    MoneyRow(String(localized: "Realized exchange gain or loss"), fx.realized)
                }
                if let original {
                    NavigationLink("Original Entry") { WorkspaceEntryDetail(model: model, entry: original) }
                }
                if let reversal {
                    NavigationLink("Linked Reversal") { WorkspaceEntryDetail(model: model, entry: reversal) }
                }
            }
            Section("Postings") {
                ForEach(entry.postings) { posting in
                    VStack(alignment: .leading) {
                        MoneyRow(model.name(posting.accountID), posting.originalAmount)
                        if posting.originalAmount.currency != posting.baseAmount.currency {
                            MoneyRow(String(localized: "Historical \(model.currency.rawValue)"), posting.baseAmount)
                        }
                        Text(posting.side.localizedTitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if canCorrect {
                Section("Corrections") {
                    Button("Edit with Correction") { editing = true }
                    Button("Undo Transaction", role: .destructive) { confirmingUndo = true }
                }
            }
        }
        .navigationTitle(entry.workspaceTitle)
        .sheet(isPresented: $editing) {
            if let fx = entry.foreignExchange {
                WorkspaceFXForm(model: model, currency: fx.transaction.amount.currency, original: fx.transaction)
            } else {
                WorkspaceJournalForm(model: model, draft: replacementDraft(), correction: entry)
            }
        }
        .sheet(isPresented: $confirmingUndo) {
            WorkspaceUndoForm(model: model, entry: entry)
        }
    }

    private var reversal: LedgerDomain.JournalEntry? {
        model.book?.snapshot.entries.first { $0.kind == .reversal(of: entry.id) }
    }

    private var original: LedgerDomain.JournalEntry? {
        switch entry.kind {
        case .reversal(let id), .replacement(let id): model.book?.snapshot.entries.first { $0.id == id }
        case .opening, .activity: nil
        }
    }

    private var canCorrect: Bool {
        if model.planning.activities.contains(where: { $0.entryID == entry.id }) { return false }
        return switch entry.kind {
        case .activity, .replacement: reversal == nil
        case .opening, .reversal: false
        }
    }

    private var status: String {
        if reversal != nil { return "Reversed" }
        switch entry.kind {
        case .activity: return "Posted"
        case .opening: return "Opening"
        case .reversal: return "Reversal"
        case .replacement: return "Replacement"
        }
    }

    private func replacementDraft() -> JournalDraft {
        JournalDraft(id: JournalDraftID(), ledgerID: entry.ledgerID, effectiveDate: entry.effectiveDate, memo: entry.memo,
                     lines: entry.postings.map {
                         PostingDraft(id: PostingDraftID(), accountID: $0.accountID, side: $0.side,
                                      originalAmount: $0.originalAmount, baseAmount: $0.baseAmount, cashFlow: $0.cashFlow)
                     })
    }
}

private struct WorkspaceUndoForm: View {
    let model: LedgerWorkspaceModel
    let entry: LedgerDomain.JournalEntry
    @State private var identity: CorrectionIdentity
    @State private var fxUndo: FXCorrection
    @State private var preview: FXCorrectionPreview?
    @Environment(\.dismiss) private var dismiss

    init(model: LedgerWorkspaceModel, entry: LedgerDomain.JournalEntry) {
        self.model = model
        self.entry = entry
        _identity = State(initialValue: CorrectionIdentity(entry))
        _fxUndo = State(initialValue: FXCorrection(original: entry.id))
    }

    var body: some View {
        NavigationStack {
            Form {
                if let preview {
                    WorkspaceFXReview(model: model, preview: preview) { self.preview = nil }
                } else {
                    Text("This creates a linked reversal dated \(WorkspaceDates.label(entry.effectiveDate)).")
                    ForEach(entry.postings) { line in
                        MoneyRow("\(line.side == .debit ? "Credit" : "Debit") \(model.name(line.accountID))", line.baseAmount)
                    }
                    WorkspaceActionButton(entry.foreignExchange == nil ? "Post Reversal" : "Review Historical Reversal") {
                        if entry.foreignExchange != nil {
                            preview = try await model.previewFXCorrection(fxUndo)
                        } else {
                            try await model.correct(entry, entry: nil, date: entry.effectiveDate, identity: identity)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Undo Transaction")
            .toolbar { Button("Cancel") { dismiss() } }
        }
    }
}

extension LedgerDomain.JournalEntry {
    var workspaceTitle: String {
        switch kind {
        case .opening: "Opening balances"
        case .reversal: "Reversal"
        case .activity, .replacement: memo.isEmpty ? (foreignExchange?.transaction.action.title ?? "Journal entry") : memo
        }
    }
}
