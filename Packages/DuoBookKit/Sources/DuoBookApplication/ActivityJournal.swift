import FinancialCore
import LedgerDomain

struct ActivityJournal {
    struct Line {
        let account: AccountID
        let side: PostingSide
        let amount: Money
        let flow: PostingCashFlow?

        init(_ account: AccountID, _ side: PostingSide, _ amount: Money, flow: CashFlowActivity? = nil) {
            self.account = account
            self.side = side
            self.amount = amount
            self.flow = flow.map { PostingCashFlow(activity: $0, cashMinorUnits: amount.minorUnits) }
        }

        init(_ account: AccountID, _ side: PostingSide, _ amount: Money, flow: PostingCashFlow) {
            self.account = account
            self.side = side
            self.amount = amount
            self.flow = flow
        }
    }

    let chart: ChartOfAccounts
    let currency: Currency
    var zero: Money { Money(minorUnits: 0, currency: currency) }

    func account(_ id: AccountID, type: AccountType? = nil, cash: Bool = false) throws -> LedgerAccount {
        let account = try chart.postingAccount(id, in: chart.ledgerID)
        guard (account.currency ?? currency) == currency, type == nil || account.classification.type == type,
              !cash || account.isCash, !account.classification.isContra else { throw PlanningError.invalidAccount }
        return account
    }

    func valid(_ amount: Money, zero: Bool = false) throws {
        guard amount.currency == currency, amount.minorUnits >= (zero ? 0 : 1) else { throw PlanningError.invalidAmount }
    }

    func entry(_ activity: WorkspaceActivity, _ lines: [Line], title: String) throws -> JournalEntry {
        let nonzero = lines.filter { $0.amount.minorUnits != 0 }
        guard activity.postingIDs.count == 5, Set(activity.postingIDs).count == 5, nonzero.count <= 5 else {
            throw PlanningError.inconsistentHistory
        }
        let postings = try zip(activity.postingIDs, nonzero).map { id, line in
            try Posting(id: id, ledgerID: chart.ledgerID, accountID: line.account, side: line.side,
                        originalAmount: line.amount, baseAmount: line.amount, ledgerCurrency: currency,
                        chart: chart, cashFlow: line.flow)
        }
        return try JournalEntry(id: activity.entryID, operationID: activity.operationID, ledgerID: chart.ledgerID,
                                effectiveDate: activity.date, baseCurrency: currency,
                                memo: activity.memo.isEmpty ? title : activity.memo, postings: postings, chart: chart)
    }

    func regular(_ activity: WorkspaceActivity, debit: AccountID, credit: AccountID, amount: Money) throws -> JournalEntry {
        try valid(amount)
        _ = try account(debit)
        _ = try account(credit)
        return try entry(activity, [Line(debit, .debit, amount), Line(credit, .credit, amount)], title: "Recurring transaction")
    }
}
