import FinancialCore
import Foundation
import LedgerDomain

extension LedgerReports {
    private typealias CashAmounts = (receipts: Money, payments: Money)

    public func cashFlowStatement(in period: AccountingPeriod, fxQuotes: [FXQuote]? = nil) throws -> CashFlowStatement {
        var beginning: Decimal = .zero
        var currencyEffect = Decimal.zero
        var totals: [CashFlowActivity: CashAmounts] = [:]
        var noncash: [CashFlowStatement.NoncashActivity] = []

        for entry in entries where entry.effectiveDate <= period.end {
            if entry.kind == .opening || entry.effectiveDate < period.start {
                for posting in entry.postings {
                    let account = try chart.postingAccount(posting.accountID, in: snapshot.ledgerID)
                    if account.isCash {
                        let units = Decimal(posting.baseAmount.minorUnits)
                        beginning = try BalanceAggregation.adding(beginning, posting.side == .debit ? units : -units)
                    }
                }
                continue
            }
            if let impact = entry.foreignExchange {
                try addCash(impact.operating, activity: .operating, totals: &totals)
                try addCash(impact.financing, activity: .financing, totals: &totals)
                var bookMovement = Decimal.zero
                for line in entry.postings {
                    let account = try chart.postingAccount(line.accountID, in: snapshot.ledgerID)
                    if account.isCash {
                        let units = Decimal(line.baseAmount.minorUnits)
                        bookMovement = try BalanceAggregation.adding(bookMovement, line.side == .debit ? units : -units)
                    }
                }
                let difference = try BalanceAggregation.adding(
                    try BalanceAggregation.adding(bookMovement, -Decimal(impact.operating.minorUnits)),
                    -Decimal(impact.financing.minorUnits)
                )
                currencyEffect = try BalanceAggregation.adding(currencyEffect, difference)
            } else {
                try classifyCash(in: entry, totals: &totals, noncash: &noncash)
            }
        }

        let operating = try section(totals[.operating])
        let investing = try section(totals[.investing])
        let financing = try section(totals[.financing])
        let activityMovement = try BalanceAggregation.adding(
            BalanceAggregation.adding(Decimal(operating.net.minorUnits), Decimal(investing.net.minorUnits)),
            Decimal(financing.net.minorUnits)
        )
        let balances = try BalanceAggregation(snapshot: snapshot, chart: chart, through: period.end)
        var ending: Decimal = .zero
        for account in chart.accountsInRollupOrder where account.isCash {
            let units = balances.directDebitPositiveBalances[account.id]?.minorUnits ?? 0
            ending = try BalanceAggregation.adding(ending, Decimal(units))
        }
        if let fxQuotes {
            let openingMark = Decimal(try fxValue(at: period.start, includingDate: false, quotes: fxQuotes).cashAdjustment.minorUnits)
            let closingMark = Decimal(try fxValue(at: period.end, includingDate: true, quotes: fxQuotes).cashAdjustment.minorUnits)
            beginning = try BalanceAggregation.adding(beginning, openingMark)
            ending = try BalanceAggregation.adding(ending, closingMark)
            currencyEffect = try BalanceAggregation.adding(currencyEffect, try BalanceAggregation.adding(closingMark, -openingMark))
        }
        let movement = try BalanceAggregation.adding(activityMovement, currencyEffect)
        guard try BalanceAggregation.adding(beginning, movement) == ending else {
            throw FinancialReportError.unreconciledCashFlow
        }

        return try CashFlowStatement(
            period: period, beginningCash: money(beginning), operating: operating, investing: investing,
            financing: financing, currencyEffect: money(currencyEffect), netChange: money(movement), endingCash: money(ending), noncashActivities: noncash
        )
    }

    public func validateCashFlow(of entry: JournalEntry) throws {
        guard entry.foreignExchange == nil else { return }
        var totals: [CashFlowActivity: CashAmounts] = [:]
        var noncash: [CashFlowStatement.NoncashActivity] = []
        try classifyCash(in: entry, totals: &totals, noncash: &noncash)
    }

    private func addCash(_ money: Money, activity: CashFlowActivity, totals: inout [CashFlowActivity: CashAmounts]) throws {
        var amounts = totals[activity, default: (zero, zero)]
        if money.minorUnits >= 0 {
            amounts.receipts = try amounts.receipts.adding(money)
        } else {
            amounts.payments = try amounts.payments.subtracting(money)
        }
        totals[activity] = amounts
    }

    private func classifyCash(
        in entry: JournalEntry,
        totals: inout [CashFlowActivity: CashAmounts],
        noncash: inout [CashFlowStatement.NoncashActivity]
    ) throws {
        var actual = (receipts: zero, payments: zero)
        var counterparts: [(posting: Posting, type: AccountType)] = []
        for posting in entry.postings {
            let account = try chart.postingAccount(posting.accountID, in: snapshot.ledgerID)
            if account.isCash {
                switch posting.side {
                case .debit: actual.receipts = try actual.receipts.adding(posting.baseAmount)
                case .credit: actual.payments = try actual.payments.adding(posting.baseAmount)
                }
            } else {
                counterparts.append((posting, account.classification.type))
            }
        }

        let net = try actual.receipts.subtracting(actual.payments)
        let hasCash = actual.receipts != zero || actual.payments != zero
        let counterpartSide: PostingSide = net.minorUnits > 0 ? .credit : .debit
        // Same-direction counterparts can explain the full net cash movement. Mixed
        // counterparts need explicit amounts to distinguish cash from noncash portions.
        let canInfer = net != zero && counterparts.allSatisfy { $0.posting.side == counterpartSide }
        var allocated = (receipts: zero, payments: zero)
        for (posting, type) in counterparts {
            let amount: Int64
            if let explicit = posting.cashFlow?.cashMinorUnits {
                amount = explicit
            } else if !hasCash {
                amount = 0
            } else if canInfer {
                amount = posting.baseAmount.minorUnits
            } else {
                throw FinancialReportError.ambiguousCashFlow(entry.id)
            }

            let activity = posting.cashFlow?.activity ?? defaultActivity(for: type)
            if amount > 0 {
                guard let activity else { throw FinancialReportError.unclassifiedCashFlow(posting.id) }
                let share = Money(minorUnits: amount, currency: snapshot.baseCurrency)
                var category = totals[activity, default: (zero, zero)]
                switch posting.side {
                case .credit:
                    category.receipts = try category.receipts.adding(share)
                    allocated.receipts = try allocated.receipts.adding(share)
                case .debit:
                    category.payments = try category.payments.adding(share)
                    allocated.payments = try allocated.payments.adding(share)
                }
                totals[activity] = category
            }

            if let activity = posting.cashFlow?.activity, activity != .operating,
               amount < posting.baseAmount.minorUnits {
                let remaining = Money(minorUnits: posting.baseAmount.minorUnits - amount, currency: snapshot.baseCurrency)
                noncash.append(CashFlowStatement.NoncashActivity(
                    entryID: entry.id, postingID: posting.id, activity: activity, side: posting.side, amount: remaining
                ))
            }
        }

        guard allocated.receipts.minorUnits <= actual.receipts.minorUnits,
              allocated.payments.minorUnits <= actual.payments.minorUnits,
              try allocated.receipts.subtracting(allocated.payments) == net else {
            throw FinancialReportError.cashAllocationMismatch(entry.id)
        }
    }

    private func defaultActivity(for type: AccountType) -> CashFlowActivity? {
        switch type {
        case .income, .expense: .operating
        case .equity: .financing
        case .asset, .liability: nil
        }
    }

    private func section(_ amounts: CashAmounts?) throws -> CashFlowStatement.Section {
        try CashFlowStatement.Section(receipts: amounts?.receipts ?? zero, payments: amounts?.payments ?? zero)
    }
}
