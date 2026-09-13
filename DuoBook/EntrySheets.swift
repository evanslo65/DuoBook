import SwiftUI
import SwiftData

struct ExpenseSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Account.name) private var accounts: [Account]
    @State private var amount = ""
    @State private var exchangeRateToBase = ""
    @State private var memo = ""
    @State private var selectedAssetID: Account.ID?
    @State private var selectedExpenseID: Account.ID?

    private var assetAccounts: [Account] {
        AccountingLedger.assetAccounts(from: accounts)
    }

    private var expenseAccounts: [Account] {
        guard let selectedAsset else { return AccountingLedger.expenseAccounts(from: accounts) }
        return AccountingLedger.expenseAccounts(from: accounts)
            .filter { $0.currencyCode == selectedAsset.currencyCode }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Amount") {
                    TextField("0.00", text: $amount)
                        .keyboardType(.decimalPad)
                }

                Section("Paid From") {
                    Picker("Account", selection: $selectedAssetID) {
                        ForEach(assetAccounts) { account in
                            Text("\(account.name) (\(account.currencyCode))").tag(Optional(account.id))
                        }
                    }
                }

                Section("Category") {
                    Picker("Expense", selection: $selectedExpenseID) {
                        ForEach(expenseAccounts) { account in
                            Text("\(account.name) (\(account.currencyCode))").tag(Optional(account.id))
                        }
                    }
                }

                if requiresExchangeRate {
                    Section("USD Reporting Rate") {
                        TextField("1 \(selectedAsset?.currencyCode ?? "") = ? USD", text: $exchangeRateToBase)
                            .keyboardType(.decimalPad)
                    }
                }

                Section("Memo") {
                    TextField("Coffee, groceries, rent...", text: $memo)
                }
            }
            .navigationTitle("Record Expense")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save()
                    }
                    .disabled(!canSave)
                }
            }
            .onAppear {
                selectedAssetID = selectedAssetID ?? assetAccounts.first?.id
                selectedExpenseID = selectedExpenseID ?? expenseAccounts.first?.id
            }
            .onChange(of: selectedAssetID) { _, _ in
                selectedExpenseID = expenseAccounts.first?.id
                exchangeRateToBase = ""
            }
        }
    }

    private var canSave: Bool {
        parsedAmount != nil
            && selectedAsset != nil
            && selectedExpense != nil
            && (!requiresExchangeRate || parsedExchangeRate != nil)
    }

    private var parsedAmount: Decimal? {
        Decimal(string: amount.replacingOccurrences(of: ",", with: ""))
    }

    private var selectedAsset: Account? {
        assetAccounts.first(where: { $0.id == selectedAssetID })
    }

    private var selectedExpense: Account? {
        expenseAccounts.first(where: { $0.id == selectedExpenseID })
    }

    private var requiresExchangeRate: Bool {
        guard let selectedAsset else { return false }
        return selectedAsset.currencyCode != CurrencyCode.baseCode
    }

    private var parsedExchangeRate: Decimal? {
        guard requiresExchangeRate else { return nil }
        guard let rate = Decimal(string: exchangeRateToBase.replacingOccurrences(of: ",", with: "")), rate > 0 else {
            return nil
        }
        return rate
    }

    private func save() {
        guard let parsedAmount, parsedAmount > 0, let selectedAsset, let selectedExpense else { return }
        AccountingLedger.recordExpense(
            amount: parsedAmount,
            from: selectedAsset,
            category: selectedExpense,
            memo: memo,
            in: modelContext,
            exchangeRateToBase: parsedExchangeRate
        )
        dismiss()
    }
}

struct IncomeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Account.name) private var accounts: [Account]
    @State private var amount = ""
    @State private var exchangeRateToBase = ""
    @State private var source = ""
    @State private var selectedAssetID: Account.ID?

    private var assetAccounts: [Account] {
        AccountingLedger.assetAccounts(from: accounts)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Amount") {
                    TextField("0.00", text: $amount)
                        .keyboardType(.decimalPad)
                }

                Section("Deposit To") {
                    Picker("Account", selection: $selectedAssetID) {
                        ForEach(assetAccounts) { account in
                            Text("\(account.name) (\(account.currencyCode))").tag(Optional(account.id))
                        }
                    }
                }

                Section("Source") {
                    TextField("Salary, refund, gift...", text: $source)
                }

                if requiresExchangeRate {
                    Section("USD Reporting Rate") {
                        TextField("1 \(selectedAsset?.currencyCode ?? "") = ? USD", text: $exchangeRateToBase)
                            .keyboardType(.decimalPad)
                    }
                }
            }
            .navigationTitle("Record Income")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save()
                    }
                    .disabled(!canSave)
                }
            }
            .onAppear {
                selectedAssetID = selectedAssetID ?? assetAccounts.first?.id
            }
            .onChange(of: selectedAssetID) { _, _ in
                exchangeRateToBase = ""
            }
        }
    }

    private var canSave: Bool {
        parsedAmount != nil && selectedAsset != nil && (!requiresExchangeRate || parsedExchangeRate != nil)
    }

    private var parsedAmount: Decimal? {
        Decimal(string: amount.replacingOccurrences(of: ",", with: ""))
    }

    private var selectedAsset: Account? {
        assetAccounts.first(where: { $0.id == selectedAssetID })
    }

    private var requiresExchangeRate: Bool {
        guard let selectedAsset else { return false }
        return selectedAsset.currencyCode != CurrencyCode.baseCode
    }

    private var parsedExchangeRate: Decimal? {
        guard requiresExchangeRate else { return nil }
        guard let rate = Decimal(string: exchangeRateToBase.replacingOccurrences(of: ",", with: "")), rate > 0 else {
            return nil
        }
        return rate
    }

    private func save() {
        guard let parsedAmount, parsedAmount > 0, let selectedAsset else { return }
        AccountingLedger.recordIncome(
            amount: parsedAmount,
            into: selectedAsset,
            sourceName: source,
            accounts: accounts,
            in: modelContext,
            exchangeRateToBase: parsedExchangeRate
        )
        dismiss()
    }
}

struct TransferSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Account.name) private var accounts: [Account]
    @State private var amountSent = ""
    @State private var amountReceived = ""
    @State private var baseAmount = ""
    @State private var memo = ""
    @State private var selectedSourceID: Account.ID?
    @State private var selectedDestinationID: Account.ID?

    private var assetAccounts: [Account] {
        AccountingLedger.assetAccounts(from: accounts)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("From") {
                    Picker("Account", selection: $selectedSourceID) {
                        ForEach(assetAccounts) { account in
                            Text("\(account.name) (\(account.currencyCode))").tag(Optional(account.id))
                        }
                    }
                    TextField("Amount", text: $amountSent)
                        .keyboardType(.decimalPad)
                }

                Section("To") {
                    Picker("Account", selection: $selectedDestinationID) {
                        ForEach(destinationAccounts) { account in
                            Text("\(account.name) (\(account.currencyCode))").tag(Optional(account.id))
                        }
                    }
                    TextField("Amount received", text: $amountReceived)
                        .keyboardType(.decimalPad)
                }

                if isCrossCurrency {
                    Section("USD Reporting Value") {
                        TextField("USD value of transfer", text: $baseAmount)
                            .keyboardType(.decimalPad)
                    }
                }

                Section("Memo") {
                    TextField("Transfer memo", text: $memo)
                }
            }
            .navigationTitle("Transfer")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save()
                    }
                    .disabled(!canSave)
                }
            }
            .onAppear {
                selectedSourceID = selectedSourceID ?? assetAccounts.first?.id
                selectedDestinationID = selectedDestinationID ?? destinationAccounts.first?.id
            }
            .onChange(of: selectedSourceID) { _, _ in
                selectedDestinationID = destinationAccounts.first?.id
                baseAmount = ""
            }
            .onChange(of: selectedDestinationID) { _, _ in
                baseAmount = ""
            }
        }
    }

    private var destinationAccounts: [Account] {
        assetAccounts.filter { $0.id != selectedSourceID }
    }

    private var selectedSource: Account? {
        assetAccounts.first(where: { $0.id == selectedSourceID })
    }

    private var selectedDestination: Account? {
        destinationAccounts.first(where: { $0.id == selectedDestinationID })
    }

    private var parsedAmountSent: Decimal? {
        Decimal(string: amountSent.replacingOccurrences(of: ",", with: ""))
    }

    private var parsedAmountReceived: Decimal? {
        Decimal(string: amountReceived.replacingOccurrences(of: ",", with: ""))
    }

    private var parsedBaseAmount: Decimal? {
        guard isCrossCurrency else { return nil }
        guard let amount = Decimal(string: baseAmount.replacingOccurrences(of: ",", with: "")), amount > 0 else {
            return nil
        }
        return amount
    }

    private var isCrossCurrency: Bool {
        guard let selectedSource, let selectedDestination else { return false }
        return selectedSource.currencyCode != selectedDestination.currencyCode
    }

    private var canSave: Bool {
        guard let parsedAmountSent, parsedAmountSent > 0,
              let parsedAmountReceived, parsedAmountReceived > 0,
              selectedSource != nil,
              selectedDestination != nil else {
            return false
        }
        if isCrossCurrency {
            return parsedBaseAmount != nil
        }
        return parsedAmountSent == parsedAmountReceived
    }

    private func save() {
        guard let parsedAmountSent, parsedAmountSent > 0,
              let parsedAmountReceived, parsedAmountReceived > 0,
              let selectedSource,
              let selectedDestination else {
            return
        }
        AccountingLedger.recordTransfer(
            amountSent: parsedAmountSent,
            from: selectedSource,
            amountReceived: parsedAmountReceived,
            into: selectedDestination,
            baseAmount: parsedBaseAmount,
            memo: memo,
            in: modelContext
        )
        dismiss()
    }
}

struct AddAccountSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Account.name) private var accounts: [Account]
    @State private var name = ""
    @State private var type: AccountType = .asset
    @State private var currency: CurrencyCode = .usd
    @State private var openingBalance = ""
    @State private var exchangeRateToBase = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Account") {
                    TextField("Name", text: $name)
                    Picker("Type", selection: $type) {
                        ForEach(AccountType.allCases) { type in
                            Text(type.displayName).tag(type)
                        }
                    }
                    Picker("Currency", selection: $currency) {
                        ForEach(CurrencyCode.allCases) { currency in
                            Text(currency.displayName).tag(currency)
                        }
                    }
                }

                if type == .asset {
                    Section("Opening Balance") {
                        TextField("Optional", text: $openingBalance)
                            .keyboardType(.decimalPad)
                    }

                    if requiresExchangeRate {
                        Section("USD Reporting Rate") {
                            TextField("1 \(currency.rawValue) = ? USD", text: $exchangeRateToBase)
                                .keyboardType(.decimalPad)
                        }
                    }
                }
            }
            .navigationTitle("Add Account")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save()
                    }
                    .disabled(!canSave)
                }
            }
        }
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (!requiresExchangeRate || parsedExchangeRate != nil)
    }

    private func save() {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let account = AccountingLedger.addAccount(
            name: cleanName,
            type: type,
            currencyCode: currency.rawValue,
            in: modelContext
        ) else { return }

        if type == .asset,
           let balance = Decimal(string: openingBalance.replacingOccurrences(of: ",", with: "")),
           balance > 0 {
            AccountingLedger.recordOpeningBalance(
                amount: balance,
                for: account,
                accounts: accounts,
                in: modelContext,
                exchangeRateToBase: parsedExchangeRate
            )
        }

        dismiss()
    }

    private var requiresExchangeRate: Bool {
        guard let balance = Decimal(string: openingBalance.replacingOccurrences(of: ",", with: "")), balance > 0 else {
            return false
        }
        return currency.rawValue != CurrencyCode.baseCode
    }

    private var parsedExchangeRate: Decimal? {
        guard requiresExchangeRate else { return nil }
        guard let rate = Decimal(string: exchangeRateToBase.replacingOccurrences(of: ",", with: "")), rate > 0 else {
            return nil
        }
        return rate
    }
}
