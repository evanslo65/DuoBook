import FinancialCore
import Foundation
import LedgerDomain

extension LedgerReports {
    public func foreignValuation(through date: AccountingDate, quotes: [FXQuote] = []) throws -> FXValuation {
        try fxValue(at: date, includingDate: true, quotes: quotes)
    }

    public func foreignExchange(in period: AccountingPeriod, quotes: [FXQuote] = []) throws -> ForeignExchangeReport {
        let opening = try fxValue(at: period.start, includingDate: false, quotes: quotes)
        let closing = try fxValue(at: period.end, includingDate: true, quotes: quotes)
        var realized = Decimal.zero
        for entry in entries where period.contains(entry.effectiveDate) {
            if let impact = entry.foreignExchange {
                realized = try BalanceAggregation.adding(realized, Decimal(impact.realized.minorUnits))
            }
        }
        let result = try money(realized)
        let unrealized = try closing.adjustment.subtracting(opening.adjustment)
        return try ForeignExchangeReport(opening: opening, closing: closing, realized: result,
                                         unrealizedChange: unrealized, net: result.adding(unrealized))
    }

    func fxValue(at date: AccountingDate, includingDate: Bool, quotes: [FXQuote]) throws -> FXValuation {
        let foreign = chart.accountsInRollupOrder.filter {
            $0.role == .posting && $0.currency.map { $0 != snapshot.baseCurrency } == true
        }
        var amounts: [AccountID: (native: Decimal, book: Decimal)] = [:]
        let foreignIDs = Set(foreign.map(\.id))
        let history = entries.filter { includingDate ? $0.effectiveDate <= date : $0.effectiveDate < date }
        let reversed = Set(history.compactMap { entry -> JournalEntryID? in
            if case .reversal(let original) = entry.kind { return original }
            return nil
        })
        var observations: [Currency: FXQuote] = [:]
        for entry in history {
            // Original events and their reversals cancel on the same accounting day.
            if let source = entry.foreignExchange?.transaction, entry.id == source.id,
               !reversed.contains(entry.id), let rate = source.rate {
                let observation = try ExchangeRate(source: source.amount.currency, destination: snapshot.baseCurrency,
                                                   destinationUnitsPerSourceUnit: rate)
                observations[source.amount.currency] = FXQuote(date: entry.effectiveDate, rate: observation)
            }
            for line in entry.postings where foreignIDs.contains(line.accountID) {
                let sign: Decimal = line.side == .debit ? 1 : -1
                let current = amounts[line.accountID] ?? (0, 0)
                amounts[line.accountID] = try (
                    BalanceAggregation.adding(current.native, sign * Decimal(line.originalAmount.minorUnits)),
                    BalanceAggregation.adding(current.book, sign * Decimal(line.baseAmount.minorUnits))
                )
            }
        }
        for quote in storedFXQuotes + quotes where quote.rate.destination == snapshot.baseCurrency &&
            (includingDate ? quote.date <= date : quote.date < date) {
            if observations[quote.rate.source].map({ $0.date > quote.date }) != true {
                observations[quote.rate.source] = quote
            }
        }

        var results: [FXValuation.Position] = []
        var adjustment = Decimal.zero
        var cash = Decimal.zero
        for account in foreign {
            guard let amount = amounts[account.id], amount.native != 0, let currency = account.currency else { continue }
            guard let quote = observations[currency] else { throw FinancialReportError.missingFXQuote(currency) }
            let liability = account.classification.type == .liability
            let sign: Decimal = liability ? -1 : 1
            let native = try BalanceAggregation.money(sign * amount.native, currency: currency, overflow: MoneyError.overflow)
            let book = try money(sign * amount.book)
            let market = try quote.rate.convert(native)
            let difference = liability ? try book.subtracting(market) : try market.subtracting(book)
            adjustment = try BalanceAggregation.adding(adjustment, Decimal(difference.minorUnits))
            if account.isCash { cash = try BalanceAggregation.adding(cash, Decimal(difference.minorUnits)) }
            results.append(FXValuation.Position(id: account.id, native: native, carrying: book, market: market,
                                               adjustment: difference, isLiability: liability, quoteDate: quote.date,
                                               usesEarlierQuote: quote.date < date))
        }
        return try FXValuation(positions: results, adjustment: money(adjustment), cashAdjustment: money(cash))
    }
}
