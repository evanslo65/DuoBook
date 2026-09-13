import DuoBookApplication
import FinancialCore
import LedgerDomain

enum StoredCommand: Codable, Sendable {
    struct Line: Codable, Sendable {
        let id: PostingID
        let ledgerID: LedgerID
        let accountID: AccountID
        let side: PostingSide
        let originalAmount: Money
        let baseAmount: Money
        let activity: String?
        let cashMinorUnits: Int64?

        init(_ posting: Posting) {
            id = posting.id
            ledgerID = posting.ledgerID
            accountID = posting.accountID
            side = posting.side
            originalAmount = posting.originalAmount
            baseAmount = posting.baseAmount
            activity = posting.cashFlow?.activity.rawValue
            cashMinorUnits = posting.cashFlow?.cashMinorUnits
        }

        func posting(baseCurrency: Currency, chart: ChartOfAccounts) throws -> Posting {
            let cashFlow: PostingCashFlow?
            if let activity, let classification = CashFlowActivity(rawValue: activity) {
                cashFlow = PostingCashFlow(activity: classification, cashMinorUnits: cashMinorUnits)
            } else {
                guard activity == nil, cashMinorUnits == nil else { throw LedgerStorageError.invalidPayload }
                cashFlow = nil
            }
            return try Posting(
                id: id, ledgerID: ledgerID, accountID: accountID, side: side,
                originalAmount: originalAmount, baseAmount: baseAmount, ledgerCurrency: baseCurrency,
                chart: chart, cashFlow: cashFlow
            )
        }
    }

    struct Entry: Codable, Sendable {
        let id: JournalEntryID
        let operationID: OperationID
        let ledgerID: LedgerID
        let date: AccountingDate
        let baseCurrency: Currency
        let memo: String
        let lines: [Line]

        init(_ entry: JournalEntry) {
            id = entry.id
            operationID = entry.operationID
            ledgerID = entry.ledgerID
            date = entry.effectiveDate
            baseCurrency = entry.baseCurrency
            memo = entry.memo
            lines = entry.postings.map(Line.init)
        }

        func entry(chart: ChartOfAccounts) throws -> JournalEntry {
            try JournalEntry(
                id: id, operationID: operationID, ledgerID: ledgerID, effectiveDate: date, baseCurrency: baseCurrency,
                memo: memo, postings: lines.map { try $0.posting(baseCurrency: baseCurrency, chart: chart) }, chart: chart
            )
        }
    }

    struct Opening: Codable, Sendable {
        struct Position: Codable, Sendable {
            let postingID: PostingID
            let accountID: AccountID
            let amount: Money
        }

        let id: JournalEntryID
        let operationID: OperationID
        let date: AccountingDate
        let positions: [Position]
        let equityAccountID: AccountID
        let equityPostingID: PostingID

        init(_ opening: OpeningPositions) {
            id = opening.id
            operationID = opening.operationID
            date = opening.effectiveDate
            positions = opening.positions.map { Position(postingID: $0.postingID, accountID: $0.accountID, amount: $0.amount) }
            equityAccountID = opening.equityAccountID
            equityPostingID = opening.equityPostingID
        }

        var request: OpeningPositions {
            OpeningPositions(
                id: id, operationID: operationID, effectiveDate: date,
                positions: positions.map { OpeningPosition(postingID: $0.postingID, accountID: $0.accountID, amount: $0.amount) },
                equityAccountID: equityAccountID, equityPostingID: equityPostingID
            )
        }
    }

    struct Correction: Codable, Sendable {
        let originalEntryID: JournalEntryID
        let reversalEntryID: JournalEntryID
        let operationID: OperationID
        let date: AccountingDate
        let postingIDs: [PostingID]
        let replacement: Entry?

        init(_ correction: JournalCorrection) {
            originalEntryID = correction.originalEntryID
            reversalEntryID = correction.reversalEntryID
            operationID = correction.operationID
            date = correction.effectiveDate
            postingIDs = correction.reversalPostingIDs
            replacement = correction.replacement.map(Entry.init)
        }

        func request(chart: ChartOfAccounts) throws -> JournalCorrection {
            try JournalCorrection(
                originalEntryID: originalEntryID, reversalEntryID: reversalEntryID, operationID: operationID,
                effectiveDate: date, reversalPostingIDs: postingIDs, replacement: replacement?.entry(chart: chart)
            )
        }
    }

    case post(Entry)
    case opening(Opening)
    case correction(Correction)
    case fx(FXTransaction)
    case fxCorrection(FXCorrection)
    case promotion(StoredDraft, Entry)

    var promotedDraft: JournalDraft? {
        if case .promotion(let draft, _) = self { return draft.draft }
        return nil
    }

    init(_ command: LedgerCommand) {
        switch command {
        case .post(let entry): self = .post(Entry(entry))
        case .opening(let opening): self = .opening(Opening(opening))
        case .correction(let correction): self = .correction(Correction(correction))
        case .fx(let transaction): self = .fx(transaction)
        case .fxCorrection(let correction): self = .fxCorrection(correction)
        }
    }

    func command(chart: ChartOfAccounts) throws -> LedgerCommand {
        switch self {
        case .post(let entry): try .post(entry.entry(chart: chart))
        case .promotion(let draft, let entry):
            try promotedEntry(draft: draft, entry: entry, chart: chart)
        case .opening(let opening): .opening(opening.request)
        case .correction(let correction): try .correction(correction.request(chart: chart))
        case .fx(let transaction): .fx(transaction)
        case .fxCorrection(let correction): .fxCorrection(correction)
        }
    }

    private func promotedEntry(draft: StoredDraft, entry: Entry, chart: ChartOfAccounts) throws -> LedgerCommand {
        let restored = try entry.entry(chart: chart)
        guard StoredDraft.matches(draft.draft, entry: restored) else { throw LedgerStorageError.invalidPayload }
        return .post(restored)
    }
}
