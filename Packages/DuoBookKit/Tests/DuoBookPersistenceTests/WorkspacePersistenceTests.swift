import DuoBookApplication
import DuoBookPersistence
import FinancialCore
import Foundation
import LedgerDomain
import Testing

struct WorkspacePersistenceTests {
    @Test func addingNamedAccountsPreservesPostedActivityAcrossReopen() async throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store")
        let repository = try await SwiftDataLedgerRepository(url: url)
        let ledgerID = LedgerID()
        let cash = LedgerAccount(id: AccountID(), ledgerID: ledgerID, classification: .init(type: .asset), role: .posting, isCash: true)
        let income = LedgerAccount(id: AccountID(), ledgerID: ledgerID, classification: .init(type: .income), role: .posting)
        let chart = try ChartOfAccounts(ledgerID: ledgerID, accounts: [cash, income])
        try await repository.create(chart: chart, baseCurrency: .twd, accountNames: [cash.id: "Wallet", income.id: "Salary"])

        let money = Money(minorUnits: 1234, currency: .twd)
        let entry = try JournalEntry(
            id: JournalEntryID(), operationID: OperationID(), ledgerID: ledgerID,
            effectiveDate: AccountingDate(key: 20_261_222), baseCurrency: .twd,
            postings: try [(cash, PostingSide.debit), (income, .credit)].map { account, side in
                try Posting(id: PostingID(), ledgerID: ledgerID, accountID: account.id, side: side,
                            originalAmount: money, baseAmount: money, ledgerCurrency: .twd, chart: chart)
            }, chart: chart
        )
        _ = try await repository.commit(.post(entry), to: ledgerID)
        let food = LedgerAccount(id: AccountID(), ledgerID: ledgerID, classification: .init(type: .expense), role: .posting)
        let foreign = LedgerAccount(id: food.id, ledgerID: LedgerID(), classification: food.classification, role: .posting)
        await #expect(throws: AccountValidationError.self) {
            try await repository.addAccount(foreign, named: "Foreign", to: ledgerID)
        }
        try await repository.addAccount(food, named: "  Food  ", to: ledgerID)
        try await repository.addAccount(food, named: "Food", to: ledgerID)
        let reopened = try await SwiftDataLedgerRepository(url: url)
        let book = try await reopened.load(ledgerID)
        #expect(book.accountNames == [cash.id: "Wallet", income.id: "Salary", food.id: "Food"])
        #expect(book.snapshot.entries == [entry])
        #expect(book.snapshot.revision == 1)
        #expect(book.snapshot.debitPositiveBalances[cash.id] == money)
    }
}
