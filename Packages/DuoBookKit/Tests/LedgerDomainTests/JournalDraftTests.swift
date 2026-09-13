import FinancialCore
import LedgerDomain
import Testing

struct JournalDraftTests {
    @Test func acceptsAnEmptyDraftAndBlankLine() {
        let ledger = LedgerID()
        let id = JournalDraftID()
        var draft = JournalDraft(id: id, ledgerID: ledger)
        let line = PostingDraft(id: PostingDraftID())

        #expect(draft.id == id)
        #expect(draft.ledgerID == ledger)
        #expect(draft.effectiveDate == nil)
        #expect(draft.memo.isEmpty)
        #expect(draft.lines.isEmpty)
        draft.lines.append(line)

        #expect(draft.lines == [line])
        #expect(line.accountID == nil)
        #expect(line.side == nil)
        #expect(line.originalAmount == nil)
        #expect(line.baseAmount == nil)
    }

    @Test func preservesPartialAndTemporarilyInvalidInputForEditing() {
        let amount = Money(minorUnits: -550, currency: .twd)
        let line = PostingDraft(id: PostingDraftID(), side: .credit, originalAmount: amount)
        let draft = JournalDraft(id: JournalDraftID(), ledgerID: LedgerID(), memo: "Unfinished", lines: [line])

        #expect(draft.effectiveDate == nil)
        #expect(draft.memo == "Unfinished")
        #expect(draft.lines.first?.side == .credit)
        #expect(draft.lines.first?.originalAmount == amount)
        #expect(draft.lines.first?.accountID == nil)
        #expect(draft.lines.first?.baseAmount == nil)
    }

    @Test func editingPreservesDraftAndLineIdentityAndOrder() throws {
        let firstID = PostingDraftID()
        let secondID = PostingDraftID()
        let saved = JournalDraft(
            id: JournalDraftID(), ledgerID: LedgerID(),
            lines: [PostingDraft(id: firstID), PostingDraft(id: secondID)]
        )
        var edited = saved
        let date = try AccountingDate(key: 20_241_231)
        let account = AccountID()
        let amount = Money(minorUnits: 725, currency: .usd)

        edited.effectiveDate = date
        edited.memo = "Groceries"
        edited.lines[0].accountID = account
        edited.lines[0].side = .debit
        edited.lines[0].originalAmount = amount
        edited.lines[0].baseAmount = amount

        #expect(edited.id == saved.id)
        #expect(edited.ledgerID == saved.ledgerID)
        #expect(edited.effectiveDate?.key == 20_241_231)
        #expect(edited.memo == "Groceries")
        #expect(edited.lines.map(\.id) == [firstID, secondID])
        #expect(edited.lines.first?.accountID == account)
        #expect(edited.lines.first?.originalAmount == amount)
        #expect(edited.lines.first?.baseAmount == amount)
        #expect(saved.lines.first?.accountID == nil)
        #expect(saved.effectiveDate == nil)
    }
}
