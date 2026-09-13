import Foundation
import SwiftData
import Testing
@testable import DuoBook

@MainActor
struct AccountPersistenceTests {
    @Test(arguments: AccountType.allCases)
    func legacyAccountNamesRetainTheirClassification(type: AccountType) {
        let account = Account(name: "Legacy", type: type)
        account.typeRawValue = type.rawValue.capitalized
        #expect(account.type == type)
    }

    @Test func expenseSurvivesContextChange() throws {
        let container = try ModelContainer(
            for: Account.self, LedgerTransaction.self, DuoBook.JournalEntry.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let writer = ModelContext(container)
        let wallet = Account(name: "Wallet", type: .asset, colorName: "teal", isCash: true)
        let meals = Account(name: "Meals", type: .expense, colorName: "orange")
        writer.insert(wallet)
        writer.insert(meals)
        try writer.save()
        AccountingLedger.recordExpense(amount: 12, from: wallet, category: meals, memo: "Lunch", in: writer)

        let reader = ModelContext(container)
        let accounts = try reader.fetch(FetchDescriptor<Account>())
        let transactions = try reader.fetch(FetchDescriptor<LedgerTransaction>())
        let restored = try #require(accounts.first { $0.id == wallet.id })
        #expect(restored.colorName == "teal")
        #expect(restored.isCash)
        #expect(transactions.count == 1)
        #expect(transactions.first?.entries.count == 2)
        let snapshot = AccountingLedger.snapshot(accounts: accounts, transactions: transactions)
        #expect(snapshot.assetsMinorUnits == -1200)
        #expect(snapshot.expensesMinorUnits == 1200)
        #expect(snapshot.isBalanced)
    }
}
