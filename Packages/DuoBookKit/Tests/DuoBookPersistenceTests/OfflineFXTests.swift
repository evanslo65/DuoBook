import DuoBookApplication
import DuoBookPersistence
import FinancialCore
import FinancialReporting
import Foundation
import LedgerDomain
import Testing

struct OfflineFXTests {
    @Test func crossYearDisposalReleasesPriorValuationAndReopens() async throws {
        let f = try Fixture()
        let repo = try await SwiftDataLedgerRepository(url: f.url)
        try await repo.create(chart: f.chart, baseCurrency: .twd)
        _ = try await repo.commit(.fx(f.exchange(acquiring: true, units: 100_000, rate: 30, day: f.dec)), to: f.id)
        let quote = FXQuote(date: f.dec, rate: try f.rate(32))
        try await repo.saveFXQuote(quote, to: f.id)
        let sale = f.exchange(acquiring: false, units: 100_000, rate: 33, day: f.jan)
        let receipt = try await repo.commit(.fx(sale), to: f.id)
        let settled = try #require(receipt.entries.first)
        #expect(throws: FXError.invalidAccounts) {
            try JournalEntry(id: JournalEntryID(), operationID: OperationID(), ledgerID: f.id,
                             effectiveDate: f.jan, baseCurrency: .twd, postings: settled.postings, chart: f.chart)
        }

        let reopened = try await SwiftDataLedgerRepository(url: f.url)
        let book = try await reopened.load(f.id)
        #expect(book.fxQuotes == [quote])
        let reports = try LedgerReports(snapshot: book.snapshot, chart: book.chart, fxQuotes: book.fxQuotes)
        let quotes: [FXQuote] = []
        let december = try AccountingPeriod(start: f.dec, end: f.dec)
        let january = try AccountingPeriod(start: f.jan, end: f.jan)
        #expect(try reports.foreignExchange(in: december, quotes: quotes).net.minorUnits == 200_000)
        #expect(try reports.foreignExchange(in: january, quotes: quotes).net.minorUnits == 100_000)
        #expect(try reports.cashFlowStatement(in: december, fxQuotes: quotes).currencyEffect.minorUnits == 200_000)
        #expect(try reports.cashFlowStatement(in: january, fxQuotes: quotes).currencyEffect.minorUnits == 100_000)
        #expect(book.snapshot.debitPositiveBalances[f.foreign.id]?.minorUnits == 0)
        #expect(try await reopened.commit(.fx(sale), to: f.id).revision == 2)
    }

    @Test func backdatedCorrectionReplaysDebtBasisAndRejectsInvalidHistory() async throws {
        let f = try Fixture()
        let repo = try await SwiftDataLedgerRepository(url: f.url)
        try await repo.create(chart: f.chart, baseCurrency: .twd)
        let borrow = f.debt(borrowing: true, units: 100_000, rate: 30, day: f.dec)
        let payment = f.debt(borrowing: false, units: 40_000, rate: 33, day: f.jan)
        _ = try await repo.commit(.fx(borrow), to: f.id)
        let receipt = try await repo.commit(.fx(payment), to: f.id)
        let before = try await repo.load(f.id)
        let tooSmall = f.debt(borrowing: true, units: 30_000, rate: 31, day: f.dec)
        await #expect(throws: FXError.self) {
            try await repo.commit(.fxCorrection(FXCorrection(original: borrow.id, replacement: tooSmall)), to: f.id)
        }
        #expect(try await repo.load(f.id).snapshot == before.snapshot)
        let revised = f.debt(borrowing: true, units: 100_000, rate: 31, day: f.dec)
        let edit = FXCorrection(original: borrow.id, replacement: revised)
        let initialReview = try await repo.previewFXCorrection(edit, in: f.id)
        #expect(initialReview.recalculatedEntries == [payment.id])
        try await repo.saveFXQuote(FXQuote(date: f.dec, rate: f.rate(31)), to: f.id)
        await #expect(throws: FXError.staleReview) { try await repo.confirmFXCorrection(initialReview) }
        let review = try await repo.previewFXCorrection(edit, in: f.id)
        let correctionReceipt = try await repo.confirmFXCorrection(review)
        #expect(try await repo.confirmFXCorrection(review) == correctionReceipt)

        let reopened = try await SwiftDataLedgerRepository(url: f.url)
        let after = try await reopened.load(f.id)
        #expect(after.snapshot.debitPositiveBalances[f.debtAccount.id]?.minorUnits == -1_860_000)
        #expect(after.snapshot.entries.contains { $0.kind == .reversal(of: borrow.id) })
        #expect(try await reopened.commit(.fx(payment), to: f.id) == receipt)
        let reports = try LedgerReports(snapshot: after.snapshot, chart: after.chart)
        let jan = try AccountingPeriod(start: f.jan, end: f.jan)
        #expect(try reports.foreignExchange(in: jan).realized.minorUnits == -80_000)
        #expect(try reports.cashFlowStatement(in: jan).financing.net.minorUnits == -1_320_000)
        try await reopened.checkIntegrity(of: f.id)
    }

    @Test func sameCurrencyTransferAndPartialDisposalsConserveEveryMinorUnit() async throws {
        let f = try Fixture()
        let repo = try await SwiftDataLedgerRepository(url: f.url)
        try await repo.create(chart: f.chart, baseCurrency: .twd)
        let second = LedgerAccount(id: AccountID(), ledgerID: f.id, classification: .init(type: .asset),
                                   role: .posting, isCash: true, currency: .usd)
        try await repo.addAccount(second, named: "USD savings", to: f.id)
        _ = try await repo.commit(.fx(f.exchange(acquiring: true, units: 3, rate: 31.6667, day: f.dec)), to: f.id)
        let transfer = FXTransaction(date: f.dec, action: .transfer, account: f.foreign.id, counterpart: second.id,
                                     amount: Money(minorUnits: 1, currency: .usd))
        let moved = try await repo.commit(.fx(transfer), to: f.id)
        #expect(moved.entries.first?.postings.map(\.baseAmount.minorUnits) == [32, 32])
        for account in [f.foreign.id, f.foreign.id, second.id] {
            let sale = FXTransaction(date: f.jan, action: .sell, account: account, counterpart: f.cash.id,
                                     amount: Money(minorUnits: 1, currency: .usd), rate: 35, gainLoss: f.income.id)
            _ = try await repo.commit(.fx(sale), to: f.id)
        }
        let book = try await repo.load(f.id)
        #expect(book.snapshot.debitPositiveBalances[f.foreign.id]?.minorUnits == 0)
        #expect(book.snapshot.debitPositiveBalances[second.id]?.minorUnits == 0)
        let report = try LedgerReports(snapshot: book.snapshot, chart: book.chart)
        #expect(try report.foreignExchange(in: AccountingPeriod(start: f.jan, end: f.jan)).realized.minorUnits == 10)
    }

    @Test func nativeDebtPaymentAndEncryptedRecoveryPreserveRatesAndBothPositions() async throws {
        let f = try Fixture()
        let repo = try await SwiftDataLedgerRepository(url: f.url)
        try await repo.create(chart: f.chart, baseCurrency: .twd)
        let units = Money(minorUnits: 10_000, currency: .usd)
        let borrow = FXTransaction(date: f.dec, action: .borrow, account: f.debtAccount.id, counterpart: f.foreign.id, amount: units, rate: 30)
        let repay = FXTransaction(date: f.jan, action: .repay, account: f.debtAccount.id, counterpart: f.foreign.id, amount: units, rate: 33)
        _ = try await repo.commit(.fx(borrow), to: f.id)
        _ = try await repo.commit(.fx(repay), to: f.id)
        let quote = FXQuote(date: f.dec, rate: try f.rate(32))
        try await repo.saveFXQuote(quote, to: f.id)
        let file = try await repo.encryptedBackup(of: f.id, password: "Synthetic test password")
        let restored = try await SwiftDataLedgerRepository(url: URL.temporaryDirectory.appending(path: "\(UUID()).store"))
        let plan = try await restored.prepareRestore(file, password: "Synthetic test password", ledgerID: f.id)
        try await restored.restore(plan)
        let book = try await restored.load(f.id)
        #expect(book.fxQuotes == [quote])
        #expect(book.snapshot.debitPositiveBalances[f.debtAccount.id]?.minorUnits == 0)
        #expect(book.snapshot.debitPositiveBalances[f.foreign.id]?.minorUnits == 0)
        let reports = try LedgerReports(snapshot: book.snapshot, chart: book.chart, fxQuotes: book.fxQuotes)
        let period = try AccountingPeriod(start: f.jan, end: f.jan)
        #expect(try reports.foreignExchange(in: period).realized.minorUnits == 0)
        #expect(try reports.cashFlowStatement(in: period, fxQuotes: []).currencyEffect.minorUnits == 10_000)
    }

    private struct Fixture {
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store")
        let id = LedgerID()
        let cash: LedgerAccount
        let foreign: LedgerAccount
        let debtAccount: LedgerAccount
        let income: LedgerAccount
        let chart: ChartOfAccounts
        let dec: AccountingDate
        let jan: AccountingDate

        init() throws {
            dec = try AccountingDate(year: 2025, month: 12, day: 31)
            jan = try AccountingDate(year: 2026, month: 1, day: 1)
            cash = LedgerAccount(id: AccountID(), ledgerID: id, classification: .init(type: .asset), role: .posting, isCash: true)
            foreign = LedgerAccount(id: AccountID(), ledgerID: id, classification: .init(type: .asset), role: .posting,
                                    isCash: true, currency: .usd)
            debtAccount = LedgerAccount(id: AccountID(), ledgerID: id, classification: .init(type: .liability), role: .posting, currency: .usd)
            income = LedgerAccount(id: AccountID(), ledgerID: id, classification: .init(type: .income), role: .posting)
            chart = try ChartOfAccounts(ledgerID: id, accounts: [cash, foreign, debtAccount, income])
        }

        func rate(_ value: Decimal) throws -> ExchangeRate {
            try ExchangeRate(source: .usd, destination: .twd, destinationUnitsPerSourceUnit: value)
        }

        func exchange(acquiring: Bool, units: Int64, rate: Decimal, day: AccountingDate) -> FXTransaction {
            FXTransaction(date: day, action: acquiring ? .buy : .sell, account: foreign.id, counterpart: cash.id,
                          amount: Money(minorUnits: units, currency: .usd), rate: rate, gainLoss: income.id)
        }

        func debt(borrowing: Bool, units: Int64, rate: Decimal, day: AccountingDate) -> FXTransaction {
            FXTransaction(date: day, action: borrowing ? .borrow : .repay, account: debtAccount.id, counterpart: cash.id,
                          amount: Money(minorUnits: units, currency: .usd), rate: rate, gainLoss: income.id)
        }
    }
}
