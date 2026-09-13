import Foundation
import SwiftData

enum AccountingLedger {
    static func assetAccounts(from accounts: [Account]) -> [Account] {
        accounts.filter { $0.type == .asset }
    }

    static func expenseAccounts(from accounts: [Account]) -> [Account] {
        accounts.filter { $0.type == .expense }
    }

    static func snapshot(accounts: [Account], transactions: [LedgerTransaction]) -> AccountingSnapshot {
        AccountingSnapshot(
            assetsMinorUnits: baseTotal(for: .asset, accounts: accounts, transactions: transactions),
            liabilitiesMinorUnits: baseTotal(for: .liability, accounts: accounts, transactions: transactions),
            equityMinorUnits: baseTotal(for: .equity, accounts: accounts, transactions: transactions),
            incomeMinorUnits: baseTotal(for: .income, accounts: accounts, transactions: transactions),
            expensesMinorUnits: baseTotal(for: .expense, accounts: accounts, transactions: transactions)
        )
    }

    static func balanceMinorUnits(for account: Account, transactions: [LedgerTransaction]) -> Int64 {
        transactions.flatMap(\.entries)
            .filter { $0.account?.id == account.id }
            .map { signedAmount($0, accountType: account.type) }
            .reduce(0, +)
    }

    static func balance(for account: Account, transactions: [LedgerTransaction]) -> Decimal {
        Decimal.minorUnits(balanceMinorUnits(for: account, transactions: transactions), currencyCode: account.currencyCode)
    }

    static func recordExpense(
        amount: Decimal,
        from assetAccount: Account,
        category expenseAccount: Account,
        memo: String,
        in modelContext: ModelContext,
        date: Date = .now,
        exchangeRateToBase: Decimal? = nil
    ) {
        guard assetAccount.currencyCode == expenseAccount.currencyCode else { return }
        let amountMinorUnits = amount.minorUnits(currencyCode: assetAccount.currencyCode)
        let baseAmountMinorUnits = baseMinorUnits(
            amountMinorUnits,
            currencyCode: assetAccount.currencyCode,
            exchangeRateToBase: exchangeRateToBase
        )
        post(
            memo: memo.isEmpty ? expenseAccount.name : memo,
            date: date,
            transactionCurrencyCode: assetAccount.currencyCode,
            exchangeRateToBase: exchangeRateToBase,
            entries: [
                JournalEntry(account: expenseAccount, side: .debit, amountMinorUnits: amountMinorUnits, baseAmountMinorUnits: baseAmountMinorUnits),
                JournalEntry(account: assetAccount, side: .credit, amountMinorUnits: amountMinorUnits, baseAmountMinorUnits: baseAmountMinorUnits)
            ],
            in: modelContext
        )
    }

    static func recordIncome(
        amount: Decimal,
        into assetAccount: Account,
        sourceName: String,
        accounts: [Account],
        in modelContext: ModelContext,
        date: Date = .now,
        exchangeRateToBase: Decimal? = nil
    ) {
        let incomeAccount = account(
            named: sourceName.isEmpty ? "Income" : sourceName,
            type: .income,
            colorName: "green",
            currencyCode: assetAccount.currencyCode,
            accounts: accounts,
            in: modelContext
        )
        let amountMinorUnits = amount.minorUnits(currencyCode: assetAccount.currencyCode)
        let baseAmountMinorUnits = baseMinorUnits(
            amountMinorUnits,
            currencyCode: assetAccount.currencyCode,
            exchangeRateToBase: exchangeRateToBase
        )
        post(
            memo: sourceName.isEmpty ? "Income" : sourceName,
            date: date,
            transactionCurrencyCode: assetAccount.currencyCode,
            exchangeRateToBase: exchangeRateToBase,
            entries: [
                JournalEntry(account: assetAccount, side: .debit, amountMinorUnits: amountMinorUnits, baseAmountMinorUnits: baseAmountMinorUnits),
                JournalEntry(account: incomeAccount, side: .credit, amountMinorUnits: amountMinorUnits, baseAmountMinorUnits: baseAmountMinorUnits)
            ],
            in: modelContext
        )
    }

    static func recordOpeningBalance(
        amount: Decimal,
        for assetAccount: Account,
        accounts: [Account],
        in modelContext: ModelContext,
        exchangeRateToBase: Decimal? = nil
    ) {
        let openingEquity = account(
            named: "Opening Balance Equity \(assetAccount.currencyCode)",
            type: .equity,
            colorName: "indigo",
            currencyCode: assetAccount.currencyCode,
            accounts: accounts,
            in: modelContext
        )
        let amountMinorUnits = amount.minorUnits(currencyCode: assetAccount.currencyCode)
        let baseAmountMinorUnits = baseMinorUnits(
            amountMinorUnits,
            currencyCode: assetAccount.currencyCode,
            exchangeRateToBase: exchangeRateToBase
        )
        post(
            memo: "Opening balance for \(assetAccount.name)",
            transactionCurrencyCode: assetAccount.currencyCode,
            exchangeRateToBase: exchangeRateToBase,
            entries: [
                JournalEntry(account: assetAccount, side: .debit, amountMinorUnits: amountMinorUnits, baseAmountMinorUnits: baseAmountMinorUnits),
                JournalEntry(account: openingEquity, side: .credit, amountMinorUnits: amountMinorUnits, baseAmountMinorUnits: baseAmountMinorUnits)
            ],
            in: modelContext
        )
    }

    @discardableResult
    static func addAccount(
        name: String,
        type: AccountType,
        currencyCode: String,
        in modelContext: ModelContext
    ) -> Account? {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { return nil }

        let account = Account(name: cleanName, type: type, colorName: defaultColor(for: type), currencyCode: currencyCode)
        modelContext.insert(account)
        try? modelContext.save()
        return account
    }

    static func recordTransfer(
        amountSent: Decimal,
        from sourceAccount: Account,
        amountReceived: Decimal,
        into destinationAccount: Account,
        baseAmount: Decimal? = nil,
        memo: String,
        in modelContext: ModelContext,
        date: Date = .now
    ) {
        let sentMinorUnits = amountSent.minorUnits(currencyCode: sourceAccount.currencyCode)
        let receivedMinorUnits = amountReceived.minorUnits(currencyCode: destinationAccount.currencyCode)
        let baseAmountMinorUnits = baseAmount?.minorUnits(currencyCode: CurrencyCode.baseCode)
            ?? baseMinorUnits(sentMinorUnits, currencyCode: sourceAccount.currencyCode, exchangeRateToBase: nil)

        post(
            memo: memo.isEmpty ? "Transfer" : memo,
            date: date,
            transactionCurrencyCode: sourceAccount.currencyCode,
            entries: [
                JournalEntry(account: destinationAccount, side: .debit, amountMinorUnits: receivedMinorUnits, baseAmountMinorUnits: baseAmountMinorUnits),
                JournalEntry(account: sourceAccount, side: .credit, amountMinorUnits: sentMinorUnits, baseAmountMinorUnits: baseAmountMinorUnits)
            ],
            in: modelContext
        )
    }

    static func recordCreditCardPurchase(
        amount: Decimal,
        liabilityAccount: Account,
        category expenseAccount: Account,
        memo: String,
        in modelContext: ModelContext,
        date: Date = .now,
        exchangeRateToBase: Decimal? = nil
    ) {
        guard liabilityAccount.currencyCode == expenseAccount.currencyCode else { return }
        let amountMinorUnits = amount.minorUnits(currencyCode: liabilityAccount.currencyCode)
        let baseAmountMinorUnits = baseMinorUnits(
            amountMinorUnits,
            currencyCode: liabilityAccount.currencyCode,
            exchangeRateToBase: exchangeRateToBase
        )

        post(
            memo: memo.isEmpty ? expenseAccount.name : memo,
            date: date,
            transactionCurrencyCode: liabilityAccount.currencyCode,
            exchangeRateToBase: exchangeRateToBase,
            entries: [
                JournalEntry(account: expenseAccount, side: .debit, amountMinorUnits: amountMinorUnits, baseAmountMinorUnits: baseAmountMinorUnits),
                JournalEntry(account: liabilityAccount, side: .credit, amountMinorUnits: amountMinorUnits, baseAmountMinorUnits: baseAmountMinorUnits)
            ],
            in: modelContext
        )
    }

    static func recordCreditCardPayment(
        amount: Decimal,
        from assetAccount: Account,
        to liabilityAccount: Account,
        memo: String,
        in modelContext: ModelContext,
        date: Date = .now,
        exchangeRateToBase: Decimal? = nil
    ) {
        guard assetAccount.currencyCode == liabilityAccount.currencyCode else { return }
        let amountMinorUnits = amount.minorUnits(currencyCode: assetAccount.currencyCode)
        let baseAmountMinorUnits = baseMinorUnits(
            amountMinorUnits,
            currencyCode: assetAccount.currencyCode,
            exchangeRateToBase: exchangeRateToBase
        )

        post(
            memo: memo.isEmpty ? "Credit card payment" : memo,
            date: date,
            transactionCurrencyCode: assetAccount.currencyCode,
            exchangeRateToBase: exchangeRateToBase,
            entries: [
                JournalEntry(account: liabilityAccount, side: .debit, amountMinorUnits: amountMinorUnits, baseAmountMinorUnits: baseAmountMinorUnits),
                JournalEntry(account: assetAccount, side: .credit, amountMinorUnits: amountMinorUnits, baseAmountMinorUnits: baseAmountMinorUnits)
            ],
            in: modelContext
        )
    }

    static func seedSampleLedgerIfNeeded(accounts: [Account], in modelContext: ModelContext) {
        guard accounts.isEmpty else { return }

        let wallet = Account(name: "Cash Wallet", type: .asset, colorName: "blue", currencyCode: "USD")
        let bank = Account(name: "Bank Account", type: .asset, colorName: "teal", currencyCode: "USD")
        let meals = Account(name: "Meals", type: .expense, colorName: "orange", currencyCode: "USD")
        let transit = Account(name: "Transit", type: .expense, colorName: "purple", currencyCode: "USD")
        let equity = Account(name: "Opening Balance Equity USD", type: .equity, colorName: "indigo", currencyCode: "USD")
        let travelCash = Account(name: "Travel Cash", type: .asset, colorName: "purple", currencyCode: "JPY")

        [wallet, bank, meals, transit, equity, travelCash].forEach(modelContext.insert)

        let openingBalance = LedgerTransaction(
            memo: "Opening balance for Bank Account",
            entries: [
                JournalEntry(account: bank, side: .debit, amountMinorUnits: 120000),
                JournalEntry(account: equity, side: .credit, amountMinorUnits: 120000)
            ]
        )
        let lunch = LedgerTransaction(
            memo: "Lunch",
            entries: [
                JournalEntry(account: meals, side: .debit, amountMinorUnits: 1250),
                JournalEntry(account: wallet, side: .credit, amountMinorUnits: 1250)
            ]
        )

        modelContext.insert(openingBalance)
        modelContext.insert(lunch)
        try? modelContext.save()
    }

    private static func post(
        memo: String,
        date: Date = .now,
        transactionCurrencyCode: String = CurrencyCode.baseCode,
        exchangeRateToBase: Decimal? = nil,
        entries: [JournalEntry],
        in modelContext: ModelContext
    ) {
        let transaction = LedgerTransaction(
            date: date,
            memo: memo,
            transactionCurrencyCode: transactionCurrencyCode,
            exchangeRateToBase: exchangeRateToBase,
            entries: entries
        )
        guard transaction.isBalanced, entries.allSatisfy({ $0.amountMinorUnits > 0 && $0.baseAmountMinorUnits > 0 }) else { return }
        guard sameCurrencyEntriesAreBalanced(entries) else { return }

        modelContext.insert(transaction)
        try? modelContext.save()
    }

    private static func baseTotal(
        for type: AccountType,
        accounts: [Account],
        transactions: [LedgerTransaction]
    ) -> Int64 {
        accounts
            .filter { $0.type == type }
            .map { baseBalanceMinorUnits(for: $0, transactions: transactions) }
            .reduce(0, +)
    }

    private static func baseBalanceMinorUnits(for account: Account, transactions: [LedgerTransaction]) -> Int64 {
        transactions.flatMap(\.entries)
            .filter { $0.account?.id == account.id }
            .map { signedBaseAmount($0, accountType: account.type) }
            .reduce(0, +)
    }

    private static func signedAmount(_ entry: JournalEntry, accountType: AccountType) -> Int64 {
        entry.side == accountType.normalSide ? entry.amountMinorUnits : -entry.amountMinorUnits
    }

    private static func signedBaseAmount(_ entry: JournalEntry, accountType: AccountType) -> Int64 {
        entry.side == accountType.normalSide ? entry.baseAmountMinorUnits : -entry.baseAmountMinorUnits
    }

    private static func account(
        named name: String,
        type: AccountType,
        colorName: String,
        currencyCode: String,
        accounts: [Account],
        in modelContext: ModelContext
    ) -> Account {
        if let existing = accounts.first(where: {
            $0.name.caseInsensitiveCompare(name) == .orderedSame
                && $0.type == type
                && $0.currencyCode == currencyCode
        }) {
            return existing
        }

        let newAccount = Account(name: name, type: type, colorName: colorName, currencyCode: currencyCode)
        modelContext.insert(newAccount)
        return newAccount
    }

    private static func baseMinorUnits(
        _ amountMinorUnits: Int64,
        currencyCode: String,
        exchangeRateToBase: Decimal?
    ) -> Int64 {
        guard currencyCode != CurrencyCode.baseCode else { return amountMinorUnits }
        let amount = Decimal.minorUnits(amountMinorUnits, currencyCode: currencyCode)
        return (amount * (exchangeRateToBase ?? 1)).minorUnits(currencyCode: CurrencyCode.baseCode)
    }

    private static func sameCurrencyEntriesAreBalanced(_ entries: [JournalEntry]) -> Bool {
        let currencies = Set(entries.map(\.currencyCode))
        guard currencies.count == 1 else { return true }

        let debitTotal = entries
            .filter { $0.side == .debit }
            .map(\.amountMinorUnits)
            .reduce(0, +)
        let creditTotal = entries
            .filter { $0.side == .credit }
            .map(\.amountMinorUnits)
            .reduce(0, +)
        return debitTotal == creditTotal
    }

    private static func defaultColor(for type: AccountType) -> String {
        switch type {
        case .asset: return "blue"
        case .liability: return "red"
        case .equity: return "indigo"
        case .income: return "green"
        case .expense: return "orange"
        }
    }
}
