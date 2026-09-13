import FinancialCore
import Foundation
import LedgerDomain

/// Journal queries and financial statements for a single immutable revision.
public struct LedgerReports: Sendable {
    public var revision: UInt64 { snapshot.revision }

    let snapshot: LedgerSnapshot
    let chart: ChartOfAccounts
    let presentation: ReportPresentation
    let entries: [JournalEntry]
    let storedFXQuotes: [FXQuote]

    public init(
        snapshot: LedgerSnapshot, chart: ChartOfAccounts, presentation: ReportPresentation = ReportPresentation(),
        fxQuotes: [FXQuote] = []
    ) throws {
        guard chart.ledgerID == snapshot.ledgerID else {
            throw BalanceAggregationError.ledgerMismatch(expected: snapshot.ledgerID, actual: chart.ledgerID)
        }
        try Self.validate(presentation, chart: chart)
        self.snapshot = snapshot
        self.chart = chart
        self.presentation = presentation
        storedFXQuotes = fxQuotes
        self.entries = snapshot.entries.enumerated().sorted { left, right in
            if left.element.effectiveDate == right.element.effectiveDate {
                return left.offset < right.offset
            }
            return left.element.effectiveDate < right.element.effectiveDate
        }.map(\.element)
    }

    public func journal(in period: AccountingPeriod? = nil) -> [JournalEntry] {
        guard let period else { return entries }
        return entries.filter { period.contains($0.effectiveDate) }
    }

    public func ledger(for accountID: AccountID, in period: AccountingPeriod) throws -> AccountLedger {
        let account = try chart.postingAccount(accountID, in: snapshot.ledgerID)
        var beginning: Money?
        var running: Decimal = .zero
        var lines: [AccountLedger.Line] = []

        for entry in entries where entry.effectiveDate <= period.end {
            let inPeriod = entry.effectiveDate >= period.start
            if inPeriod, beginning == nil { beginning = try money(running) }

            for posting in entry.postings where posting.accountID == accountID {
                let amount = Decimal(posting.baseAmount.minorUnits)
                let movement = posting.side == account.classification.normalSide ? amount : -amount
                running = try BalanceAggregation.adding(running, movement)
                if inPeriod {
                    lines.append(AccountLedger.Line(
                        entryID: entry.id, effectiveDate: entry.effectiveDate, posting: posting,
                        runningBalance: try? money(running)
                    ))
                }
            }
        }

        let ending = try money(running)
        return AccountLedger(
            accountID: accountID, period: period, beginningBalance: beginning ?? ending,
            endingBalance: ending, lines: lines
        )
    }

    public func trialBalance(through date: AccountingDate) throws -> TrialBalance {
        let balances = try BalanceAggregation(snapshot: snapshot, chart: chart, through: date)
        var rows: [TrialBalance.Row] = []
        var debits = zero
        var credits = zero
        for account in chart.accountsInRollupOrder where account.role == .posting {
            let balance = balances.directDebitPositiveBalances[account.id] ?? zero
            let debit = balance.minorUnits > 0 ? balance : zero
            let credit = balance.minorUnits < 0 ? try balance.negated() : zero
            rows.append(TrialBalance.Row(accountID: account.id, debit: debit, credit: credit))
            debits = try debits.adding(debit)
            credits = try credits.adding(credit)
        }
        guard debits == credits else { throw FinancialReportError.unbalancedTrialBalance }
        return TrialBalance(through: date, rows: rows, totalDebits: debits, totalCredits: credits)
    }

    public func incomeStatement(in period: AccountingPeriod) throws -> IncomeStatement {
        let accounts = try BalanceAggregation(
            snapshot: snapshot, chart: chart, through: period.end, startingAt: period.start, includeOpening: false
        )
        let income = accounts.typeTotals[.income] ?? zero
        let expenses = accounts.typeTotals[.expense] ?? zero
        return IncomeStatement(
            period: period, accounts: accounts, categories: try incomeCategories(accounts),
            income: income, expenses: expenses,
            netIncome: try income.subtracting(expenses)
        )
    }

    public func balanceSheet(through date: AccountingDate, fiscalYearStartingMonth: Int = 1) throws -> BalanceSheet {
        let fiscalYear = try AccountingPeriod.fiscalYear(containing: date, startingMonth: fiscalYearStartingMonth)
        let current = try incomeStatement(in: AccountingPeriod(start: fiscalYear.start, end: date))
        let accounts = try BalanceAggregation(snapshot: snapshot, chart: chart, through: date)
        let liquidity = try liquidityDetails(accounts)
        let assets = try (accounts.typeTotals[.asset] ?? zero).adding(liquidity.overpayments)
        let liabilities = try (accounts.typeTotals[.liability] ?? zero).adding(liquidity.overpayments)
        let contributed = accounts.typeTotals[.equity] ?? zero
        let income = Decimal((accounts.typeTotals[.income] ?? zero).minorUnits)
        let expenses = Decimal((accounts.typeTotals[.expense] ?? zero).minorUnits)
        let earnings = try BalanceAggregation.adding(income, -expenses)
        let prior = try money(BalanceAggregation.adding(earnings, -Decimal(current.netIncome.minorUnits)))
        let equity = try money(BalanceAggregation.adding(Decimal(contributed.minorUnits), earnings))
        guard try liabilities.adding(equity) == assets else { throw FinancialReportError.unbalancedBalanceSheet }
        return BalanceSheet(
            through: date, accounts: accounts, assets: assets, liabilities: liabilities,
            assetLiquidity: liquidity.assets, liabilityLiquidity: liquidity.liabilities,
            cardOverpayments: liquidity.overpayments, postedEquity: contributed,
            priorEarnings: prior, currentEarnings: current.netIncome, equity: equity
        )
    }

    var zero: Money { Money(minorUnits: 0, currency: snapshot.baseCurrency) }

    func money(_ amount: Decimal) throws -> Money {
        try BalanceAggregation.money(amount, currency: snapshot.baseCurrency, overflow: MoneyError.overflow)
    }
}
