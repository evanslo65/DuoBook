import FinancialCore
import FinancialReporting
import Foundation
import LedgerDomain
import Testing

struct V02ReportingTests {
    @Test(arguments: [Currency.twd, .usd])
    func datasetAReconcilesAllThreeStatementsAndQueries(currency: Currency) async throws {
        let fixture = try DatasetA(currency: currency)
        let ledger = fixture.ledger()
        _ = try await ledger.applyOpeningPositions(fixture.opening())
        for step in DatasetA.activity {
            _ = try await ledger.apply(fixture.entry(step))
        }
        try await ledger.checkIntegrity()
        let period = try january()
        let reports = try LedgerReports(snapshot: await ledger.snapshot(), chart: fixture.chart)
        let position = try reports.balanceSheet(through: period.end)
        let income = try reports.incomeStatement(in: period)
        let cash = try reports.cashFlowStatement(in: period)
        let trial = try reports.trialBalance(through: period.end)
        let bank = try reports.ledger(for: fixture.accountID(.bank), in: period)
        let journal = reports.journal(in: period)

        #expect(reports.revision == 10)
        #expect(position.assets.minorUnits == 20_950_000)
        #expect(position.liabilities.minorUnits == 4_700_000)
        #expect(position.postedEquity.minorUnits == 11_000_000)
        #expect(position.priorEarnings.minorUnits == 0)
        #expect(position.currentEarnings.minorUnits == 5_250_000)
        #expect(position.equity.minorUnits == 16_250_000)
        #expect(try position.liabilities.adding(position.equity) == position.assets)
        #expect(income.income.minorUnits == 8_000_000)
        #expect(income.expenses.minorUnits == 2_750_000)
        #expect(income.netIncome == Money(minorUnits: 5_250_000, currency: currency))
        #expect(position.currentEarnings == income.netIncome)
        #expect(cash.beginningCash.minorUnits == 11_000_000)
        #expect(cash.operating.receipts.minorUnits == 8_000_000)
        #expect(cash.operating.payments.minorUnits == 2_550_000)
        #expect(cash.operating.net.minorUnits == 5_450_000)
        #expect(cash.investing.net.minorUnits == -3_000_000)
        #expect(cash.financing.net.minorUnits == 4_500_000)
        #expect(cash.endingCash.minorUnits == 17_950_000)
        #expect(cash.noncashActivities.isEmpty)
        #expect(trial.totalDebits.minorUnits == 23_700_000)
        #expect(trial.totalDebits == trial.totalCredits)
        #expect(!trial.rows.contains { $0.accountID == fixture.accountID(.cashGroup) })
        #expect(trial.rows.first { $0.accountID == fixture.accountID(.bank) }?.debit == bank.endingBalance)
        #expect(bank.beginningBalance.minorUnits == 0)
        #expect(bank.endingBalance.minorUnits == 16_750_000)
        #expect(bank.lines.count == 8)
        #expect(journal.count == 10)
        #expect(journal.first?.kind == .opening)
        #expect(journal.last?.postings.count == 3)
    }

    @Test func virtualClosingSeparatesPriorAndCurrentFiscalEarnings() async throws {
        let fixture = try ReportingFixture()
        let ledger = fixture.ledger()
        let old = try AccountingDate(year: 2025, month: 6, day: 30)
        let current = try AccountingDate(year: 2025, month: 7, day: 1)
        _ = try await ledger.apply(fixture.entry(on: old, [(fixture.cash.id, .debit, 700), (fixture.income.id, .credit, 700)]))
        _ = try await ledger.apply(fixture.entry(on: current, [(fixture.cash.id, .debit, 500), (fixture.income.id, .credit, 500)]))
        _ = try await ledger.apply(fixture.entry(on: current, [(fixture.expense.id, .debit, 100), (fixture.cash.id, .credit, 100)]))
        let reports = try await fixture.reports(ledger)
        let position = try reports.balanceSheet(through: current, fiscalYearStartingMonth: 7)
        #expect(position.priorEarnings.minorUnits == 700)
        #expect(position.currentEarnings.minorUnits == 400)
        #expect(position.equity.minorUnits == 1_100)
        #expect(position.assets == position.equity)
    }

    @Test func journalAndLedgerOrderBackdatedEntriesAndIncludeBothPeriodEndpoints() async throws {
        let fixture = try ReportingFixture()
        let ledger = fixture.ledger()
        let future = try AccountingDate(year: 2025, month: 2, day: 1)
        let period = try january()
        let last = try fixture.entry(on: period.end, [(fixture.cash.id, .debit, 30), (fixture.income.id, .credit, 30)])
        let first = try fixture.entry(on: period.start, [(fixture.cash.id, .debit, 10), (fixture.income.id, .credit, 10)])
        let second = try fixture.entry(on: period.start, [(fixture.cash.id, .debit, 20), (fixture.income.id, .credit, 20)])
        let later = try fixture.entry(on: future, [(fixture.cash.id, .debit, 40), (fixture.income.id, .credit, 40)])
        for entry in [last, first, second, later] { _ = try await ledger.apply(entry) }
        let reports = try await fixture.reports(ledger)
        let account = try reports.ledger(for: fixture.cash.id, in: period)
        #expect(reports.journal(in: period) == [first, second, last])
        #expect(account.lines.map(\.entryID) == [first.id, second.id, last.id])
        #expect(account.lines.compactMap { $0.runningBalance?.minorUnits } == [10, 30, 60])
        let next = try reports.ledger(for: fixture.cash.id, in: AccountingPeriod(start: future, end: future))
        #expect(next.beginningBalance.minorUnits == 60)
        #expect(next.endingBalance.minorUnits == 100)
    }

    @Test func cashFlowEliminatesTransfersButRetainsFeesAndReversalClassifications() async throws {
        let fixture = try ReportingFixture()
        let ledger = fixture.ledger()
        let period = try january()
        let funding = try fixture.entry(on: period.start, [(fixture.cash.id, .debit, 1_000), (fixture.income.id, .credit, 1_000)])
        _ = try await ledger.apply(funding)
        let transfer = try fixture.entry(on: period.start, [
            (fixture.cash.id, .credit, 305), (fixture.wallet.id, .debit, 300), (fixture.expense.id, .debit, 5),
        ])
        _ = try await ledger.apply(transfer)
        let loanPosting = try fixture.posting(fixture.debt.id, .credit, 400, cashFlow: PostingCashFlow(activity: .financing))
        let borrowing = try fixture.entry(on: period.start, postings: [
            fixture.posting(fixture.cash.id, .debit, 400), loanPosting,
        ])
        _ = try await ledger.apply(borrowing)
        let before = try await fixture.reports(ledger).cashFlowStatement(in: period)
        #expect(before.financing.net.minorUnits == 400)
        let reversal = try await ledger.applyCorrection(JournalCorrection(
            originalEntryID: borrowing.id, reversalEntryID: JournalEntryID(), operationID: OperationID(),
            effectiveDate: period.end, reversalPostingIDs: [PostingID(), PostingID()]
        ))
        #expect(reversal.reversal.postings.last?.cashFlow == loanPosting.cashFlow)
        try await ledger.checkIntegrity()
        let cash = try await fixture.reports(ledger).cashFlowStatement(in: period)
        #expect(cash.operating.receipts.minorUnits == 1_000)
        #expect(cash.operating.payments.minorUnits == 5)
        #expect(cash.financing.receipts.minorUnits == 400)
        #expect(cash.financing.payments.minorUnits == 400)
        #expect(cash.endingCash.minorUnits == 995)
    }

    @Test func partiallyFinancedPurchaseReportsActualCashAndDisclosesNoncashPortion() async throws {
        let fixture = try ReportingFixture()
        let ledger = fixture.ledger()
        let period = try january()
        let purchase = try fixture.entry(on: period.start, postings: [
            fixture.posting(fixture.equipment.id, .debit, 1_000,
                            cashFlow: PostingCashFlow(activity: .investing, cashMinorUnits: 200)),
            fixture.posting(fixture.debt.id, .credit, 800,
                            cashFlow: PostingCashFlow(activity: .financing, cashMinorUnits: 0)),
            fixture.posting(fixture.cash.id, .credit, 200),
        ])
        _ = try await ledger.apply(purchase)
        let cash = try await fixture.reports(ledger).cashFlowStatement(in: period)
        #expect(cash.investing.payments.minorUnits == 200)
        #expect(cash.financing.net.minorUnits == 0)
        #expect(cash.endingCash.minorUnits == -200)
        #expect(cash.noncashActivities.map(\.amount.minorUnits) == [800, 800])
        #expect(cash.noncashActivities.map(\.postingID) == purchase.postings.prefix(2).map(\.id))
    }

    @Test func equalGrossBorrowingAndPurchaseRemainVisibleWithExplicitAllocation() async throws {
        let fixture = try ReportingFixture()
        let ledger = fixture.ledger()
        let period = try january()
        let entry = try fixture.entry(on: period.start, postings: [
            fixture.posting(fixture.cash.id, .debit, 800),
            fixture.posting(fixture.debt.id, .credit, 800, cashFlow: PostingCashFlow(activity: .financing, cashMinorUnits: 800)),
            fixture.posting(fixture.equipment.id, .debit, 800, cashFlow: PostingCashFlow(activity: .investing, cashMinorUnits: 800)),
            fixture.posting(fixture.cash.id, .credit, 800),
        ])
        _ = try await ledger.apply(entry)
        let cash = try await fixture.reports(ledger).cashFlowStatement(in: period)
        #expect(cash.financing.receipts.minorUnits == 800)
        #expect(cash.investing.payments.minorUnits == 800)
        #expect(cash.endingCash.minorUnits == 0)
        #expect(cash.noncashActivities.isEmpty)
    }

    @Test func cashFlowRejectsUnclassifiedDebtAmbiguousSplitsAndAllocationMismatch() async throws {
        let fixture = try ReportingFixture()
        let period = try january()
        let borrowing = try fixture.entry(on: period.start, [(fixture.cash.id, .debit, 100), (fixture.debt.id, .credit, 100)])
        let ambiguous = try fixture.entry(on: period.start, [
            (fixture.cash.id, .credit, 200), (fixture.equipment.id, .debit, 1_000), (fixture.debt.id, .credit, 800),
        ])
        let mismatch = try fixture.entry(on: period.start, postings: [
            fixture.posting(fixture.cash.id, .credit, 200),
            fixture.posting(fixture.equipment.id, .debit, 1_000,
                            cashFlow: PostingCashFlow(activity: .investing, cashMinorUnits: 201)),
            fixture.posting(fixture.debt.id, .credit, 800,
                            cashFlow: PostingCashFlow(activity: .financing, cashMinorUnits: 0)),
        ])
        for (entry, error) in [
            (borrowing, FinancialReportError.unclassifiedCashFlow(borrowing.postings[1].id)),
            (ambiguous, .ambiguousCashFlow(ambiguous.id)),
            (mismatch, .cashAllocationMismatch(mismatch.id)),
        ] {
            let ledger = fixture.ledger()
            _ = try await ledger.apply(entry)
            let reports = try await fixture.reports(ledger)
            #expect(throws: error) { try reports.cashFlowStatement(in: period) }
        }
    }

    @Test func cashFlowUsesExplicitAssetClassificationAndDisclosesEntirelyNoncashAcquisitions() async throws {
        let fixture = try ReportingFixture()
        let period = try january()
        let unclassifiedSale = try fixture.entry(on: period.start, [
            (fixture.cash.id, .debit, 100), (fixture.equipment.id, .credit, 100),
        ])
        let ledger = fixture.ledger()
        _ = try await ledger.apply(unclassifiedSale)
        let reports = try await fixture.reports(ledger)
        #expect(throws: FinancialReportError.unclassifiedCashFlow(unclassifiedSale.postings[1].id)) {
            try reports.cashFlowStatement(in: period)
        }

        let noncashLedger = fixture.ledger()
        _ = try await noncashLedger.apply(fixture.entry(on: period.start, postings: [
            fixture.posting(fixture.equipment.id, .debit, 800, cashFlow: PostingCashFlow(activity: .investing)),
            fixture.posting(fixture.debt.id, .credit, 800, cashFlow: PostingCashFlow(activity: .financing)),
        ]))
        let cash = try await fixture.reports(noncashLedger).cashFlowStatement(in: period)
        #expect(cash.endingCash.minorUnits == 0)
        #expect(cash.investing.net.minorUnits == 0)
        #expect(cash.financing.net.minorUnits == 0)
        #expect(cash.noncashActivities.map(\.amount.minorUnits) == [800, 800])
    }

    @Test func rejectsInvalidPostingMetadataAndForeignReportChart() async throws {
        let fixture = try ReportingFixture()
        let other = try ReportingFixture()
        let snapshot = await fixture.ledger().snapshot()
        #expect(throws: BalanceAggregationError.ledgerMismatch(expected: fixture.chart.ledgerID, actual: other.chart.ledgerID)) {
            try LedgerReports(snapshot: snapshot, chart: other.chart)
        }
        #expect(throws: PostingValidationError.cashFlowOnCashAccount) {
            try fixture.posting(fixture.cash.id, .debit, 100, cashFlow: PostingCashFlow(activity: .operating))
        }
        #expect(throws: PostingValidationError.invalidCashAllocation) {
            try fixture.posting(fixture.expense.id, .debit, 100,
                                cashFlow: PostingCashFlow(activity: .operating, cashMinorUnits: 101))
        }
    }

    @Test func balanceSheetSplitsMaturityAndMovesCardOverpaymentsToCurrentAssets() async throws {
        let fixture = try ReportingFixture()
        let ledger = fixture.ledger()
        let date = try january().start
        _ = try await ledger.apply(fixture.entry(on: date, [(fixture.cash.id, .debit, 1_000), (fixture.income.id, .credit, 1_000)]))
        _ = try await ledger.apply(fixture.entry(on: date, [(fixture.equipment.id, .debit, 900), (fixture.debt.id, .credit, 900)]))
        _ = try await ledger.apply(fixture.entry(on: date, [(fixture.wallet.id, .debit, 40), (fixture.cash.id, .credit, 40)]))
        let snapshot = await ledger.snapshot()
        let configured = try LedgerReports(snapshot: snapshot, chart: fixture.chart, presentation: ReportPresentation(
            liquidity: [fixture.debt.id: .split(current: Money(minorUnits: 300, currency: .twd)),
                        fixture.equipment.id: .noncurrent]
        ))
        let position = try configured.balanceSheet(through: date)
        #expect(position.assetLiquidity.current.minorUnits == 1_000)
        #expect(position.assetLiquidity.noncurrent.minorUnits == 900)
        #expect(position.liabilityLiquidity.current.minorUnits == 300)
        #expect(position.liabilityLiquidity.noncurrent.minorUnits == 600)
        _ = try await ledger.apply(fixture.entry(on: date, [(fixture.debt.id, .debit, 950), (fixture.cash.id, .credit, 950)]))
        let overpaid = try LedgerReports(snapshot: await ledger.snapshot(), chart: fixture.chart, presentation: ReportPresentation(
            liquidity: [fixture.equipment.id: .noncurrent], creditCards: [fixture.debt.id]
        )).balanceSheet(through: date)
        #expect(overpaid.cardOverpayments.minorUnits == 50)
        #expect(overpaid.assets.minorUnits == 1_000)
        #expect(overpaid.assetLiquidity.current.minorUnits == 100)
        #expect(overpaid.liabilities.minorUnits == 0)
        #expect(overpaid.equity.minorUnits == 1_000)
    }

    @Test func incomeReportSeparatesInvestmentResultsAndRatesOnlyPositiveRegularIncome() async throws {
        let fixture = try ReportingFixture()
        let ledger = fixture.ledger()
        let period = try january()
        _ = try await ledger.apply(fixture.entry(on: period.start, [(fixture.cash.id, .debit, 200), (fixture.income.id, .credit, 200)]))
        _ = try await ledger.apply(fixture.entry(on: period.start, [(fixture.cash.id, .debit, 50), (fixture.returnIncome.id, .credit, 50)]))
        _ = try await ledger.apply(fixture.entry(on: period.end, [(fixture.expense.id, .debit, 100), (fixture.cash.id, .credit, 100)]))
        let snapshot = await ledger.snapshot()
        let income = try LedgerReports(snapshot: snapshot, chart: fixture.chart, presentation: ReportPresentation(
            incomeCategories: [fixture.returnIncome.id: .investment]
        )).incomeStatement(in: period)
        #expect(income.categories[.regular]?.netIncome.minorUnits == 100)
        #expect(income.categories[.investment]?.netIncome.minorUnits == 50)
        #expect(income.netIncome.minorUnits == 150)
        #expect(income.regularSavingsRate == Decimal(string: "0.5"))
        let allInvestment = try LedgerReports(snapshot: snapshot, chart: fixture.chart, presentation: ReportPresentation(
            incomeCategories: [fixture.returnIncome.id: .investment, fixture.income.id: .investment]
        )).incomeStatement(in: period)
        #expect(allInvestment.regularSavingsRate == nil)
    }

    @Test func rejectsUnsupportedPresentationAccountsAndOutOfRangeMaturitySplits() async throws {
        let fixture = try ReportingFixture()
        let ledger = fixture.ledger()
        let date = try january().start
        _ = try await ledger.apply(fixture.entry(on: date, [(fixture.cash.id, .debit, 100), (fixture.debt.id, .credit, 100)]))
        let snapshot = await ledger.snapshot()
        #expect(throws: FinancialReportError.invalidPresentationAccount(fixture.cash.id)) {
            try LedgerReports(snapshot: snapshot, chart: fixture.chart, presentation: ReportPresentation(creditCards: [fixture.cash.id]))
        }
        let reports = try LedgerReports(snapshot: snapshot, chart: fixture.chart, presentation: ReportPresentation(
            liquidity: [fixture.debt.id: .split(current: Money(minorUnits: 101, currency: .twd))]
        ))
        #expect(throws: FinancialReportError.invalidLiquiditySplit(fixture.debt.id)) {
            try reports.balanceSheet(through: date)
        }
    }

    private func january() throws -> AccountingPeriod {
        try AccountingPeriod(start: AccountingDate(key: 20_250_101), end: AccountingDate(key: 20_250_131))
    }
}

private struct ReportingFixture {
    let chart: ChartOfAccounts
    let cash: LedgerAccount
    let wallet: LedgerAccount
    let income: LedgerAccount
    let expense: LedgerAccount
    let returnIncome: LedgerAccount
    let debt: LedgerAccount
    let equipment: LedgerAccount

    init() throws {
        let id = LedgerID()
        func account(_ type: AccountType, cash: Bool = false) -> LedgerAccount {
            LedgerAccount(id: AccountID(), ledgerID: id, classification: AccountClassification(type: type),
                          role: .posting, isCash: cash)
        }
        cash = account(.asset, cash: true)
        wallet = account(.asset, cash: true)
        income = account(.income)
        expense = account(.expense)
        returnIncome = account(.income)
        debt = account(.liability)
        equipment = account(.asset)
        chart = try ChartOfAccounts(ledgerID: id, accounts: [cash, wallet, income, expense, returnIncome, debt, equipment])
    }

    func ledger() -> InMemoryLedger { InMemoryLedger(chart: chart, baseCurrency: .twd) }

    func reports(_ ledger: InMemoryLedger) async throws -> LedgerReports {
        try LedgerReports(snapshot: await ledger.snapshot(), chart: chart)
    }

    func posting(
        _ account: AccountID, _ side: PostingSide, _ units: Int64, cashFlow: PostingCashFlow? = nil
    ) throws -> Posting {
        let amount = Money(minorUnits: units, currency: .twd)
        return try Posting(id: PostingID(), ledgerID: chart.ledgerID, accountID: account, side: side,
                           originalAmount: amount, baseAmount: amount, ledgerCurrency: .twd,
                           chart: chart, cashFlow: cashFlow)
    }

    func entry(on date: AccountingDate, _ lines: [(AccountID, PostingSide, Int64)]) throws -> JournalEntry {
        try entry(on: date, postings: lines.map { try posting($0.0, $0.1, $0.2) })
    }

    func entry(on date: AccountingDate, postings: [Posting]) throws -> JournalEntry {
        try JournalEntry(id: JournalEntryID(), operationID: OperationID(), ledgerID: chart.ledgerID,
                         effectiveDate: date, baseCurrency: .twd, postings: postings, chart: chart)
    }
}
