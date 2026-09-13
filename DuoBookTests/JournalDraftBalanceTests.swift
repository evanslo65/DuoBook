import FinancialCore
import Foundation
import LedgerDomain
import SwiftData
import Testing
@testable import DuoBook

@MainActor
struct JournalDraftBalanceTests {
    @Test func editingAnIncompleteDraftAndCompletingItLeavesPostedBalancesIntact() throws {
        let container = try ModelContainer(
            for: Account.self, LedgerTransaction.self, DuoBook.JournalEntry.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        let wallet = Account(name: "Wallet", type: .asset)
        let groceries = Account(name: "Groceries", type: .expense)
        context.insert(wallet)
        context.insert(groceries)
        try context.save()
        AccountingLedger.recordOpeningBalance(amount: 100, for: wallet, accounts: [wallet, groceries], in: context)

        let walletID = AccountID(rawValue: wallet.id)
        let groceriesID = AccountID(rawValue: groceries.id)
        let expense = Money(minorUnits: 2_500, currency: .usd)
        var draft = JournalDraft(id: JournalDraftID(), ledgerID: LedgerID(), lines: [
            PostingDraft(id: PostingDraftID(), accountID: walletID, originalAmount: expense)
        ])

        #expect(draft.lines.first?.side == nil)
        try expectOnlyOpeningBalance(in: container, wallet: wallet, groceries: groceries)

        draft.effectiveDate = try AccountingDate(key: 20_241_231)
        draft.memo = "Groceries"
        draft.lines[0].side = .credit
        draft.lines[0].baseAmount = expense
        draft.lines.append(PostingDraft(
            id: PostingDraftID(), accountID: groceriesID, side: .debit, originalAmount: expense, baseAmount: expense
        ))
        #expect(draft.lines.map(\.side) == [.credit, .debit])
        try expectOnlyOpeningBalance(in: container, wallet: wallet, groceries: groceries)
    }

    private func expectOnlyOpeningBalance(in container: ModelContainer, wallet: Account, groceries: Account) throws {
        let reader = ModelContext(container)
        let transactions = try reader.fetch(FetchDescriptor<LedgerTransaction>())
        #expect(transactions.count == 1)
        #expect(AccountingLedger.balanceMinorUnits(for: wallet, transactions: transactions) == 10_000)
        #expect(AccountingLedger.balanceMinorUnits(for: groceries, transactions: transactions) == 0)
    }
}
