import FinancialCore
import LedgerDomain

struct StoredDraft: Codable, Sendable {
    struct Line: Codable, Sendable {
        let id: PostingDraftID
        let accountID: AccountID?
        let side: PostingSide?
        let originalAmount: Money?
        let baseAmount: Money?
        let cashFlow: PostingCashFlow?

        init(_ line: PostingDraft) {
            id = line.id
            accountID = line.accountID
            side = line.side
            originalAmount = line.originalAmount
            baseAmount = line.baseAmount
            cashFlow = line.cashFlow
        }

        var draft: PostingDraft {
            PostingDraft(id: id, accountID: accountID, side: side, originalAmount: originalAmount,
                         baseAmount: baseAmount, cashFlow: cashFlow)
        }
    }

    let id: JournalDraftID
    let ledgerID: LedgerID
    let effectiveDate: AccountingDate?
    let memo: String
    let lines: [Line]

    init(_ draft: JournalDraft) {
        id = draft.id
        ledgerID = draft.ledgerID
        effectiveDate = draft.effectiveDate
        memo = draft.memo
        lines = draft.lines.map(Line.init)
    }

    var draft: JournalDraft {
        JournalDraft(id: id, ledgerID: ledgerID, effectiveDate: effectiveDate, memo: memo, lines: lines.map(\.draft))
    }

    static func matches(_ draft: JournalDraft, entry: JournalEntry) -> Bool {
        entry.kind == .activity && draft.ledgerID == entry.ledgerID && draft.effectiveDate == entry.effectiveDate &&
            draft.memo == entry.memo && draft.lines.count == entry.postings.count &&
            zip(draft.lines, entry.postings).allSatisfy { line, posting in
                line.accountID == posting.accountID && line.side == posting.side &&
                    line.originalAmount == posting.originalAmount && line.baseAmount == posting.baseAmount &&
                    (line.cashFlow == nil || line.cashFlow == posting.cashFlow)
            }
    }
}
