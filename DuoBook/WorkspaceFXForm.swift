import DuoBookPersistence
import FinancialCore
import LedgerDomain
import SwiftUI

struct WorkspaceFXForm: View {
    let model: LedgerWorkspaceModel
    let currency: Currency
    let original: JournalEntryID?
    @Environment(\.dismiss) private var dismiss
    @State private var preview: FXCorrectionPreview?
    @State private var id = JournalEntryID()
    @State private var operation = OperationID()
    @State private var reversal = JournalEntryID()
    @State private var lines = (0..<5).map { _ in PostingID() }
    @State private var reversalLines = (0..<5).map { _ in PostingID() }
    @State private var action: FXTransaction.Action
    @State private var account: AccountID?
    @State private var counterpart: AccountID?
    @State private var gainLoss: AccountID?
    @State private var feeCash: AccountID?
    @State private var feeExpense: AccountID?
    @State private var amount: String
    @State private var rate: String
    @State private var actual: String
    @State private var fee: String
    @State private var memo: String
    @State private var date: Date

    init(model: LedgerWorkspaceModel, currency: Currency, original: FXTransaction? = nil) {
        self.model = model
        self.currency = currency
        self.original = original?.id
        _action = State(initialValue: original?.action ?? .buy)
        _account = State(initialValue: original?.account)
        _counterpart = State(initialValue: original?.counterpart)
        _gainLoss = State(initialValue: original?.gainLoss)
        _feeCash = State(initialValue: original?.fee?.cashAccount)
        _feeExpense = State(initialValue: original?.fee?.expenseAccount)
        _amount = State(initialValue: Self.display(original?.amount.majorUnits))
        _rate = State(initialValue: Self.display(original?.rate))
        _actual = State(initialValue: Self.display(original?.actualBaseAmount?.majorUnits))
        _fee = State(initialValue: Self.display(original?.fee?.amount.majorUnits))
        _memo = State(initialValue: original?.memo ?? "")
        _date = State(initialValue: original.flatMap { WorkspaceDates.instant($0.date) } ?? .now)
    }

    var body: some View {
        NavigationStack {
            Form {
                if let preview {
                    WorkspaceFXReview(model: model, preview: preview) { self.preview = nil }
                } else {
                    editor
                }
            }
            .navigationTitle(original == nil ? "Foreign Currency" : "Correct Foreign Currency")
            .toolbar { Button("Cancel") { dismiss() } }
            .onChange(of: action) {
                if !foreignAccounts.contains(where: { $0.id == account }) { account = nil }
                if !counterpartAccounts.contains(where: { $0.id == counterpart }) { counterpart = nil }
            }
        }
    }

    @ViewBuilder
    private var editor: some View {
        Section {
            Picker("Activity", selection: $action) {
                ForEach(FXTransaction.Action.allCases, id: \.self) { kind in
                    Text(kind.title).tag(kind)
                }
            }
            WorkspaceAccountPicker(isDebt ? "Foreign debt" : "Foreign cash", selection: $account,
                                   accounts: foreignAccounts, model: model)
            WorkspaceAccountPicker(action == .spend ? "Expense" : "Other cash account", selection: $counterpart,
                                   accounts: counterpartAccounts, model: model)
            TextField("Amount (\(currency.rawValue))", text: $amount).keyboardType(.decimalPad)
            if action != .transfer {
                TextField("\(model.currency.rawValue) per \(currency.rawValue)", text: $rate).keyboardType(.decimalPad)
                TextField("Actual \(model.currency.rawValue) (optional)", text: $actual).keyboardType(.decimalPad)
                if action == .sell || action == .spend || action == .repay {
                    WorkspaceAccountPicker("FX gain or loss income account", selection: $gainLoss,
                                           accounts: model.bookCurrencyAccounts.filter { $0.classification.type == .income },
                                           model: model, emptyLabel: "Choose")
                }
            }
            DatePicker("Date", selection: $date, displayedComponents: .date)
            TextField("Memo", text: $memo)
        } footer: {
            Text(action == .transfer ? "Transfers preserve the original carrying cost." :
                    "Enter the rate as book currency per one foreign unit. Enter any fee separately.")
        }
        Section("Fee") {
            TextField("Fee (\(model.currency.rawValue), optional)", text: $fee).keyboardType(.decimalPad)
            if !fee.isEmpty {
                WorkspaceAccountPicker("Fee paid from", selection: $feeCash,
                                       accounts: model.bookCurrencyAccounts.filter(\.isCash), model: model)
                WorkspaceAccountPicker("Fee expense", selection: $feeExpense,
                                       accounts: model.bookCurrencyAccounts.filter { $0.classification.type == .expense },
                                       model: model)
            }
        }
        if original != nil {
            Text("The reversal uses the original date. The ledger recalculates later costs before applying the replacement.")
                .foregroundStyle(.secondary)
        }
        WorkspaceActionButton(original == nil ? "Post" : "Review Historical Correction") {
            let event = try transaction()
            if let original {
                preview = try await model.previewFXCorrection(FXCorrection(
                    original: original, replacement: event, operationID: operation,
                    reversalID: reversal, reversalPostingIDs: reversalLines
                ))
            } else {
                try await model.commitFX(event)
                dismiss()
            }
        }
        .disabled(account == nil || counterpart == nil || amount.isEmpty || (action != .transfer && rate.isEmpty))
    }

    private var isDebt: Bool { action == .borrow || action == .repay }

    private var foreignAccounts: [LedgerAccount] {
        model.postingAccounts.filter { $0.currency == currency && (isDebt ? $0.classification.type == .liability : $0.isCash) }
    }

    private var counterpartAccounts: [LedgerAccount] {
        switch action {
        case .buy, .sell: return model.bookCurrencyAccounts.filter(\.isCash)
        case .transfer: return foreignAccounts.filter { $0.id != account }
        case .spend: return model.bookCurrencyAccounts.filter { $0.classification.type == .expense }
        case .borrow, .repay: return model.postingAccounts.filter(\.isCash)
        }
    }

    private func transaction() throws -> FXTransaction {
        guard let account, let counterpart else { throw FXError.invalidAccounts }
        let appliedFee: FXTransaction.Fee?
        if fee.isEmpty {
            appliedFee = nil
        } else {
            guard let feeCash, let feeExpense else { throw FXError.invalidAccounts }
            appliedFee = try .init(cashAccount: feeCash, expenseAccount: feeExpense, amount: WorkspaceAmount.parse(fee, currency: model.currency))
        }
        return try FXTransaction(
            id: id, operationID: operation, date: WorkspaceDates.day(date), action: action, account: account,
            counterpart: counterpart, amount: WorkspaceAmount.parse(amount, currency: currency),
            rate: action == .transfer ? nil : WorkspaceAmount.rate(rate),
            actualBaseAmount: actual.isEmpty || action == .transfer ? nil : WorkspaceAmount.parse(actual, currency: model.currency),
            gainLoss: gainLoss, fee: appliedFee, memo: memo, postingIDs: lines
        )
    }

    private static func display(_ amount: Decimal?) -> String {
        amount?.formatted(.number.grouping(.never).precision(.fractionLength(0...18))) ?? ""
    }
}

struct WorkspaceFXReview: View {
    let model: LedgerWorkspaceModel
    let preview: FXCorrectionPreview
    let back: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Section("Historical correction") {
            LabeledContent("Reversal date", value: WorkspaceDates.label(preview.originalDate))
            if let replacement = preview.replacementDate {
                LabeledContent("Replacement date", value: WorkspaceDates.label(replacement))
            }
            LabeledContent("Entries recalculated", value: preview.recalculatedEntries.count.formatted())
            ForEach(preview.recalculatedEntries, id: \.self) { id in
                if let entry = model.book?.snapshot.entries.first(where: { $0.id == id }) {
                    LabeledContent(entry.workspaceTitle, value: WorkspaceDates.label(entry.effectiveDate))
                }
            }
        }
        Button("Back to Edit", action: back)
        WorkspaceActionButton("Confirm Historical Correction") {
            try await model.confirmFXCorrection(preview)
            dismiss()
        }
    }
}

extension FXTransaction.Action {
    var title: String {
        switch self {
        case .buy: "Buy Foreign Currency"
        case .sell: "Sell Foreign Currency"
        case .transfer: "Transfer Foreign Cash"
        case .spend: "Spend Foreign Cash"
        case .borrow: "Record Foreign Loan"
        case .repay: "Repay Foreign Principal"
        }
    }
}
