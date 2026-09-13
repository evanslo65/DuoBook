import FinancialCore
import LedgerDomain
import SwiftUI

struct WorkspaceGuidedForm: View {
    let model: LedgerWorkspaceModel
    let kind: GuidedEntryKind
    @Environment(\.dismiss) private var dismiss
    @State private var id = JournalDraftID()
    @State private var lineIDs = [PostingDraftID(), PostingDraftID()]
    @State private var source: AccountID?
    @State private var destination: AccountID?
    @State private var date = Date.now
    @State private var memo = ""
    @State private var amount = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Amount (\(model.currency.rawValue))", text: $amount).keyboardType(.decimalPad)
                WorkspaceAccountPicker(kind.sourceLabel, selection: $source,
                                       accounts: model.regularPostingAccounts.filter { kind.accepts($0, source: true) }, model: model)
                WorkspaceAccountPicker(kind.destinationLabel, selection: $destination,
                                       accounts: model.regularPostingAccounts.filter { kind.accepts($0, source: false) }, model: model)
                DatePicker("Date", selection: $date, displayedComponents: .date)
                TextField("Memo", text: $memo)
                WorkspaceActionButton("Post \(kind.localizedName)") {
                    guard let source, let destination else { throw WorkspaceError.invalidAccounts }
                    let draft = try model.guidedDraft(
                        kind, id: id, lineIDs: lineIDs, date: WorkspaceDates.day(date), memo: memo, from: source, to: destination,
                        amount: WorkspaceAmount.parse(amount, currency: model.currency)
                    )
                    _ = try await model.post(draft)
                    dismiss()
                }
            }
            .navigationTitle(kind.localizedName)
            .toolbar { Button("Cancel") { dismiss() } }
        }
    }
}

struct WorkspaceJournalForm: View {
    let model: LedgerWorkspaceModel
    @State private var id: JournalDraftID
    @State private var saved: JournalDraft?
    let original: LedgerDomain.JournalEntry?
    @State private var correction: CorrectionIdentity?
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date
    @State private var hasDate: Bool
    @State private var memo: String
    @State private var lines: [WorkspacePostingInput]

    init(model: LedgerWorkspaceModel, draft: JournalDraft, saved: JournalDraft? = nil, correction: LedgerDomain.JournalEntry? = nil) {
        self.model = model
        _id = State(initialValue: draft.id)
        _saved = State(initialValue: saved)
        original = correction
        _correction = State(initialValue: correction.map(CorrectionIdentity.init))
        _memo = State(initialValue: draft.memo)
        _date = State(initialValue: draft.effectiveDate.flatMap(WorkspaceDates.instant) ?? .now)
        _hasDate = State(initialValue: draft.effectiveDate != nil)
        let initial = draft.lines.map(WorkspacePostingInput.init)
        _lines = State(initialValue: initial.isEmpty ? [WorkspacePostingInput(), WorkspacePostingInput()] : initial)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Memo", text: $memo).accessibilityIdentifier("entry.memo")
                    if correction == nil { Toggle("Set date", isOn: $hasDate) }
                    if hasDate { DatePicker("Date", selection: $date, displayedComponents: .date) }
                    if let original {
                        Text("Posting will reverse “\(original.workspaceTitle)” and record the replacement below.")
                    }
                }
                ForEach($lines) { $line in
                    Section("Posting \(position(line.id))") {
                        WorkspacePostingFields(model: model, line: $line)
                        Button("Remove Posting", role: .destructive) { lines.removeAll { $0.id == line.id } }
                    }
                }
                Button("Add Posting", systemImage: "plus") { lines.append(WorkspacePostingInput()) }
                Section("Totals") {
                    if let totals = try? totals() {
                        MoneyRow(String(localized: "Debits"), totals.debit)
                        MoneyRow(String(localized: "Credits"), totals.credit)
                    } else {
                        Text("Complete the amounts to see totals.")
                    }
                }
                if let original, let correction {
                    WorkspaceActionButton("Post Correction") {
                        try await model.correct(original, entry: draft(), date: WorkspaceDates.day(date), identity: correction)
                        dismiss()
                    }
                } else {
                    WorkspaceActionButton("Save Draft", id: "entry.saveDraft") {
                        try await model.save(draft())
                        dismiss()
                    }
                    WorkspaceActionButton("Post Journal Entry") {
                        _ = try await model.post(draft(), replacing: saved)
                        dismiss()
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(correction == nil ? "Journal Entry" : "Edit Transaction")
            .toolbar { Button("Cancel") { dismiss() } }
        }
    }

    private func position(_ id: PostingDraftID) -> Int {
        lines.firstIndex { $0.id == id }.map { $0 + 1 } ?? 1
    }

    private func draft() throws -> JournalDraft {
        try JournalDraft(id: id, ledgerID: model.ledgerID, effectiveDate: hasDate ? WorkspaceDates.day(date) : nil,
                         memo: memo, lines: lines.map { try $0.draft(currency: model.currency) })
    }

    private func totals() throws -> (debit: Money, credit: Money) {
        let zero = Money(minorUnits: 0, currency: model.currency)
        var debit = zero
        var credit = zero
        for line in lines {
            guard let side = line.side, !line.amount.isEmpty else { continue }
            let money = try WorkspaceAmount.parse(line.amount, currency: model.currency)
            switch side {
            case .debit: debit = try debit.adding(money)
            case .credit: credit = try credit.adding(money)
            }
        }
        return (debit, credit)
    }
}

private struct WorkspacePostingFields: View {
    let model: LedgerWorkspaceModel
    @Binding var line: WorkspacePostingInput

    var body: some View {
        WorkspaceAccountPicker("Account", selection: $line.account, accounts: model.regularPostingAccounts, model: model)
            .onChange(of: line.account) {
                if model.regularPostingAccounts.contains(where: { $0.id == line.account && $0.isCash }) {
                    line.activity = nil
                    line.cashShare = ""
                }
            }
        Picker("Side", selection: $line.side) {
            Text("Choose").tag(nil as LedgerDomain.PostingSide?)
            Text("Debit").tag(Optional(LedgerDomain.PostingSide.debit))
            Text("Credit").tag(Optional(LedgerDomain.PostingSide.credit))
        }
        TextField("Amount (\(model.currency.rawValue))", text: $line.amount).keyboardType(.decimalPad)
        if model.regularPostingAccounts.contains(where: { $0.id == line.account && !$0.isCash }) {
            Picker("Cash flow activity", selection: $line.activity) {
                Text("Automatic").tag(nil as CashFlowActivity?)
                ForEach(CashFlowActivity.allCases, id: \.self) { activity in
                    Text(activity.localizedTitle).tag(Optional(activity))
                }
            }
            if line.activity != nil {
                TextField("Cash portion (optional)", text: $line.cashShare).keyboardType(.decimalPad)
            }
        }
    }
}

private struct WorkspacePostingInput: Identifiable {
    let id: PostingDraftID
    var account: AccountID?
    var side: LedgerDomain.PostingSide?
    var amount: String
    var activity: CashFlowActivity?
    var cashShare: String

    init(_ draft: PostingDraft = PostingDraft(id: PostingDraftID())) {
        id = draft.id
        account = draft.accountID
        side = draft.side
        amount = draft.originalAmount.map { $0.majorUnits.formatted(.number.grouping(.never)) } ?? ""
        activity = draft.cashFlow?.activity
        if let currency = draft.baseAmount?.currency, let share = draft.cashFlow?.cashMinorUnits {
            cashShare = Money(minorUnits: share, currency: currency).majorUnits.formatted(.number.grouping(.never))
        } else {
            cashShare = ""
        }
    }

    func draft(currency: Currency) throws -> PostingDraft {
        let amount = try amount.isEmpty ? nil : WorkspaceAmount.parse(amount, currency: currency)
        let flow = try activity.map {
            PostingCashFlow(activity: $0, cashMinorUnits: cashShare.isEmpty ? nil : try WorkspaceAmount.parse(cashShare, currency: currency).minorUnits)
        }
        return PostingDraft(id: id, accountID: account, side: side, originalAmount: amount, baseAmount: amount, cashFlow: flow)
    }
}
