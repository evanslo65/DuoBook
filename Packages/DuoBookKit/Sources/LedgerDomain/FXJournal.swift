import FinancialCore
import Foundation

struct FXJournal {
    struct Event {
        let transaction: FXTransaction
        let operationID: OperationID
        let kind: JournalEntryKind
        let sequence: Int
    }

    private struct Position {
        var quantity: Int64 = 0
        var basis: Int64 = 0

        mutating func acquire(_ quantity: Int64, cost: Int64) throws {
            let (updatedQuantity, quantityOverflow) = self.quantity.addingReportingOverflow(quantity)
            let (updatedBasis, basisOverflow) = basis.addingReportingOverflow(cost)
            guard !quantityOverflow, !basisOverflow else { throw MoneyError.overflow }
            self.quantity = updatedQuantity
            basis = updatedBasis
        }

        mutating func dispose(_ units: Int64, account: AccountID) throws -> Int64 {
            guard units <= quantity else { throw FXError.insufficientPosition(account) }
            if units == quantity {
                let remaining = basis
                self = Position()
                return remaining
            }
            var cost = Decimal(basis)
            var share = Decimal(units)
            var product = Decimal()
            guard NSDecimalMultiply(&product, &cost, &share, .bankers) == .noError else { throw MoneyError.overflow }
            // Dividing a repeating decimal can lose precision. Round the exact integer
            // quotient using its remainder so ties are independent of decimal division.
            let divisor = Decimal(quantity)
            var fraction = product / divisor
            var quotient = Decimal()
            NSDecimalRound(&quotient, &fraction, 0, .down)
            if quotient * divisor > product { quotient -= 1 }
            if (quotient + 1) * divisor <= product { quotient += 1 }
            let remainder = product - quotient * divisor
            var allocated = NSDecimalNumber(decimal: quotient).int64Value
            if remainder * 2 > divisor || (remainder * 2 == divisor && allocated % 2 != 0) { allocated += 1 }
            quantity -= units
            basis -= allocated
            return allocated
        }
    }

    let chart: ChartOfAccounts
    let currency: Currency
    private var positions: [AccountID: Position] = [:]

    init(chart: ChartOfAccounts, currency: Currency) {
        self.chart = chart
        self.currency = currency
    }

    mutating func project(_ events: [Event]) throws -> [JournalEntryID: JournalEntry] {
        var projected: [JournalEntryID: JournalEntry] = [:]
        for event in events.sorted(by: {
            if $0.transaction.date != $1.transaction.date { return $0.transaction.date < $1.transaction.date }
            return $0.sequence < $1.sequence
        }) {
            projected[event.transaction.id] = try entry(for: event)
        }
        return projected
    }

    private mutating func entry(for event: Event) throws -> JournalEntry {
        let tx = event.transaction
        let native = tx.amount.currency
        guard native != currency, Set([native, currency]) == Set([.usd, .twd]) else { throw FXError.unsupportedPair }
        guard tx.amount.minorUnits > 0 else { throw FXError.invalidAmount }
        guard tx.postingIDs.count == 5, Set(tx.postingIDs).count == 5 else { throw FXError.invalidIdentity }
        let account = try chart.postingAccount(tx.account, in: chart.ledgerID)
        let counterpart = try chart.postingAccount(tx.counterpart, in: chart.ledgerID)
        let debt = tx.action == .borrow || tx.action == .repay
        let transfer = tx.action == .transfer
        let otherCurrency = counterpart.currency ?? currency
        let nativeDebtCash = debt && otherCurrency == native
        guard account.id != counterpart.id, account.currency == native,
              debt ? counterpart.isCash && account.classification == AccountClassification(type: .liability) : account.isCash,
              otherCurrency == (transfer || nativeDebtCash ? native : currency),
              tx.action == .spend ? counterpart.classification == AccountClassification(type: .expense) : counterpart.isCash else {
            throw FXError.invalidAccounts
        }

        let rateValue: Money
        if transfer {
            guard tx.rate == nil, tx.actualBaseAmount == nil else { throw FXError.conversionMismatch }
            rateValue = money(0)
        } else {
            guard let rate = tx.rate, rate > 0, !rate.isNaN else { throw FXError.missingRate }
            rateValue = try ExchangeRate(source: native, destination: currency, destinationUnitsPerSourceUnit: rate).convert(tx.amount)
            if let actual = tx.actualBaseAmount, actual != rateValue { throw FXError.conversionMismatch }
        }
        let acquired = tx.action == .buy || tx.action == .borrow
        var position = positions[account.id, default: Position()]
        let basis: Money
        if acquired {
            basis = rateValue
            try position.acquire(tx.amount.minorUnits, cost: basis.minorUnits)
        } else {
            basis = money(try position.dispose(tx.amount.minorUnits, account: account.id))
        }
        guard basis.minorUnits > 0, transfer || rateValue.minorUnits > 0 else { throw FXError.zeroCarryingAmount }
        positions[account.id] = position
        let counterpartBasis: Money
        if transfer || (nativeDebtCash && acquired) {
            counterpartBasis = transfer ? basis : rateValue
            try positions[counterpart.id, default: Position()].acquire(
                tx.amount.minorUnits, cost: counterpartBasis.minorUnits
            )
        } else if nativeDebtCash {
            counterpartBasis = money(try positions[counterpart.id, default: Position()]
                .dispose(tx.amount.minorUnits, account: counterpart.id))
            guard counterpartBasis.minorUnits > 0 else { throw FXError.zeroCarryingAmount }
        } else {
            counterpartBasis = rateValue
        }

        let foreignSide: PostingSide = (acquired != debt) ? .debit : .credit
        var lines = [
            try posting(tx.postingIDs[0], account.id, foreignSide, tx.amount, basis),
            try posting(tx.postingIDs[1], counterpart.id, foreignSide.opposite,
                        transfer || nativeDebtCash ? tx.amount : rateValue, counterpartBasis),
        ]
        var realized = money(0)
        var operating = money(0)
        var financing = money(0)
        if !acquired && !transfer {
            realized = debt ? try basis.subtracting(counterpartBasis) : try rateValue.subtracting(basis)
        }
        if realized.minorUnits != 0 {
            guard let gainLoss = tx.gainLoss else { throw FXError.invalidAccounts }
            let result = try chart.postingAccount(gainLoss, in: chart.ledgerID)
            guard result.classification == AccountClassification(type: .income) else { throw FXError.invalidAccounts }
            let positive = realized.minorUnits > 0
            let amount = positive ? realized : try realized.negated()
            lines.append(try posting(tx.postingIDs[2], gainLoss, positive ? .credit : .debit, amount, amount))
        }
        if debt { financing = acquired ? rateValue : try rateValue.negated() }
        if tx.action == .spend { operating = try rateValue.negated() }
        if let fee = tx.fee {
            let cash = try chart.postingAccount(fee.cashAccount, in: chart.ledgerID)
            let expense = try chart.postingAccount(fee.expenseAccount, in: chart.ledgerID)
            guard fee.amount.currency == currency, fee.amount.minorUnits > 0 else { throw FXError.invalidAmount }
            guard cash.isCash, (cash.currency ?? currency) == currency,
                  expense.classification == AccountClassification(type: .expense) else { throw FXError.invalidAccounts }
            lines.append(try posting(tx.postingIDs[3], cash.id, .credit, fee.amount, fee.amount))
            lines.append(try posting(tx.postingIDs[4], expense.id, .debit, fee.amount, fee.amount))
            operating = try operating.subtracting(fee.amount)
        }

        return try JournalEntry(
            kind: event.kind, id: tx.id, operationID: event.operationID, ledgerID: chart.ledgerID,
            effectiveDate: tx.date, baseCurrency: currency, memo: tx.memo, postings: lines, chart: chart,
            foreignExchange: FXImpact(transaction: tx, realized: realized, operating: operating, financing: financing)
        )
    }

    private func money(_ units: Int64) -> Money { Money(minorUnits: units, currency: currency) }

    private func posting(_ id: PostingID, _ account: AccountID, _ side: PostingSide, _ original: Money, _ base: Money) throws -> Posting {
        try Posting(id: id, ledgerID: chart.ledgerID, accountID: account, side: side,
                    originalAmount: original, baseAmount: base, ledgerCurrency: currency, chart: chart,
                    cashFlow: nil, permitsForeign: true)
    }
}
