import DuoBookApplication
import DuoBookPersistence
import FinancialCore
import FinancialReporting
import Foundation
import LedgerDomain
import SwiftData
import Testing
@testable import DuoBook

@MainActor
struct WorkspaceWorkflowTests {
    @Test func prototypeMigrationPreservesIDsAndBalancesWithoutReplacingExistingBooks() async throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let sourceURL = folder.appending(path: "prototype.store")
        let schema = Schema([Account.self, LedgerTransaction.self, DuoBook.JournalEntry.self])
        let instant = Date(timeIntervalSince1970: 1_767_227_400) // 2026-01-01 00:30 UTC
        let ids = try writePrototype(at: sourceURL, schema: schema, date: instant)
        let source = try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, url: sourceURL, allowsSave: false, cloudKitDatabase: .none)
        ])
        let context = ModelContext(source)
        let ledgerID = LedgerID()
        let zone = try #require(TimeZone(identifier: "America/New_York"))
        let history = try PrototypeMigration.history(in: context, ledgerID: ledgerID, timeZone: zone)
        let destinationURL = folder.appending(path: "workspace.store")
        let repository = try await SwiftDataLedgerRepository(url: destinationURL)
        let plan = try await repository.prepareInitialHistory(chart: history.chart, baseCurrency: .usd,
                                                               names: history.names, entries: history.entries)
        #expect(plan.accountCount == 2)
        #expect(plan.entryCount == 1)
        await #expect(throws: LedgerStorageError.ledgerNotFound(ledgerID)) { try await repository.load(ledgerID) }
        try await repository.restore(plan)
        let reopened = try await SwiftDataLedgerRepository(url: destinationURL)
        try await reopened.checkIntegrity(of: ledgerID)
        let migrated = try await reopened.load(ledgerID)
        let entry = try #require(migrated.snapshot.entries.first)
        let expectedDate = try AccountingDate(key: 20251231)
        #expect(entry.effectiveDate == expectedDate)
        #expect(entry.id.rawValue == ids.transaction)
        #expect(Set(entry.postings.map(\.id.rawValue)) == ids.postings)
        #expect(migrated.snapshot.debitPositiveBalances[AccountID(rawValue: ids.cash)]?.minorUnits == 2_345)
        let rolledUp = try LedgerReports(snapshot: migrated.snapshot, chart: migrated.chart)
        #expect(try rolledUp.balanceSheet(through: expectedDate).assets.minorUnits == 2_345)
        #expect(try rolledUp.trialBalance(through: expectedDate).totalCredits.minorUnits == 2_345)
        #expect(try await reopened.auditTrail(for: ledgerID).first?.recordedAt == instant)
        #expect(try context.fetch(FetchDescriptor<LedgerTransaction>()).map(\.id) == [ids.transaction])
        await #expect(throws: LedgerStorageError.ledgerAlreadyExists(ledgerID)) {
            try await repository.prepareInitialHistory(chart: history.chart, baseCurrency: .usd,
                                                       names: history.names, entries: history.entries)
        }
        await #expect(throws: LedgerRecoveryError.ledgerChanged) { try await repository.restore(plan) }
    }

    @Test func prototypeMigrationRejectsUnknownAccountsAndForeignAmounts() throws {
        let schema = Schema([Account.self, LedgerTransaction.self, DuoBook.JournalEntry.self])
        let container = try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        ])
        let context = ModelContext(container)
        let account = Account(name: "Fixture", type: .asset)
        account.typeRawValue = "Unknown"
        context.insert(account)
        try context.save()
        #expect(throws: PrototypeMigration.Failure.invalidAccount) {
            try PrototypeMigration.history(in: context, ledgerID: LedgerID(), timeZone: .gmt)
        }
        account.typeRawValue = "Asset"
        account.currencyCode = "TWD"
        try context.save()
        #expect(throws: PrototypeMigration.Failure.unsupportedCurrency) {
            try PrototypeMigration.history(in: context, ledgerID: LedgerID(), timeZone: .gmt)
        }
    }

    private func writePrototype(at url: URL, schema: Schema, date: Date) throws
        -> (cash: UUID, transaction: UUID, postings: Set<UUID>) {
        let container = try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        ])
        let context = ModelContext(container)
        let cash = Account(name: "Wallet", type: .asset, isCash: true)
        let salary = Account(name: "Pay", type: .income)
        salary.typeRawValue = "Income"
        context.insert(cash)
        context.insert(salary)
        let lines = [
            DuoBook.JournalEntry(account: cash, side: .debit, amountMinorUnits: 2_345),
            DuoBook.JournalEntry(account: salary, side: .credit, amountMinorUnits: 2_345)
        ]
        let transaction = LedgerTransaction(date: date, memo: "Synthetic salary", entries: lines)
        context.insert(transaction)
        try context.save()
        return (cash.id, transaction.id, Set(lines.map(\.id)))
    }

    @Test func guidedAndCompoundActivityReopenAndReconcileAfterCorrection() async throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store")
        let ledgerID = LedgerID()
        let workspace = LedgerWorkspaceModel(url: url, ledgerID: ledgerID)
        try await workspace.open()
        #expect(workspace.book == nil)
        try await workspace.create(currency: .twd)
        let wallet = try #require(workspace.accounts.first { workspace.name($0.id) == String(localized: "Wallet") })
        let salary = try #require(workspace.accounts.first { workspace.name($0.id) == String(localized: "Salary") })
        let food = try #require(workspace.accounts.first { workspace.name($0.id) == String(localized: "Food") })
        let other = try #require(workspace.accounts.first { workspace.name($0.id) == String(localized: "Other expenses") })
        let day = try AccountingDate(key: 20_261_222)
        let receipt = try workspace.guidedDraft(.income, date: day, memo: "Pay", from: salary.id, to: wallet.id,
                                                amount: Money(minorUnits: 20_000, currency: .twd))
        _ = try await workspace.post(receipt)

        let incomplete = JournalDraft(id: JournalDraftID(), ledgerID: ledgerID, effectiveDate: day, memo: "Split lunch")
        try await workspace.save(incomplete)
        #expect(workspace.book?.snapshot.revision == 1)
        var draft = incomplete
        draft.lines = [line(food.id, .debit, 1_200), line(other.id, .debit, 800), line(wallet.id, .credit, 1_999)]
        await #expect(throws: JournalEntryValidationError.self) { try await workspace.post(draft, replacing: incomplete) }
        #expect(workspace.drafts == [incomplete])
        draft.lines[2].baseAmount = Money(minorUnits: 2_000, currency: .twd)
        draft.lines[2].originalAmount = draft.lines[2].baseAmount
        let expense = try await workspace.post(draft, replacing: incomplete)
        #expect(workspace.drafts.isEmpty)

        let reopened = LedgerWorkspaceModel(url: url, ledgerID: ledgerID)
        try await reopened.open()
        let period = try AccountingPeriod(start: day, end: day)
        let reports = try reopened.reports()
        #expect(try reports.incomeStatement(in: period).expenses.minorUnits == 2_000)
        #expect(try reports.cashFlowStatement(in: period).endingCash.minorUnits == 18_000)
        #expect(try reports.balanceSheet(through: day).assets.minorUnits == 18_000)
        #expect(try reports.trialBalance(through: day).totalDebits.minorUnits == 20_000)

        let identity = CorrectionIdentity(expense)
        let replacement = try reopened.guidedDraft(.expense, date: day, memo: "Corrected lunch", from: wallet.id, to: food.id,
                                                    amount: Money(minorUnits: 1_500, currency: .twd))
        try await reopened.correct(expense, entry: replacement, date: day, identity: identity)
        #expect(try reopened.reports().cashFlowStatement(in: period).endingCash.minorUnits == 18_500)
        #expect(try reopened.reports().journal().count == 4)
        let corrected = try #require(try reopened.reports().journal().last)
        try await reopened.correct(corrected, entry: nil, date: day, identity: CorrectionIdentity(corrected))
        #expect(try reopened.reports().incomeStatement(in: period).expenses.minorUnits == 0)
    }

    @Test func aSavedCashClassificationSurvivesReopenAndPosting() async throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store")
        let ledgerID = LedgerID()
        let workspace = LedgerWorkspaceModel(url: url, ledgerID: ledgerID)
        try await workspace.open()
        try await workspace.create(currency: .usd)
        let equity = try #require(workspace.accounts.first { workspace.name($0.id) == String(localized: "Opening equity") })
        let wallet = try #require(workspace.accounts.first { workspace.name($0.id) == String(localized: "Wallet") })
        let asset = AccountID()
        try await workspace.addAccount(id: asset, name: "Equipment", type: .asset, role: .posting, parent: nil, cash: false)
        let day = try AccountingDate(key: 20_261_222)
        let opening = Money(minorUnits: 12_000, currency: .usd)
        try await workspace.openCash(account: wallet.id, equity: equity.id, date: day, amount: opening, id: JournalEntryID())
        let purchase = Money(minorUnits: 4_000, currency: .usd)
        var draft = JournalDraft(id: JournalDraftID(), ledgerID: ledgerID, effectiveDate: day, memo: "Equipment", lines: [
            PostingDraft(id: PostingDraftID(), accountID: asset, side: .debit, originalAmount: purchase, baseAmount: purchase),
            PostingDraft(id: PostingDraftID(), accountID: wallet.id, side: .credit, originalAmount: purchase, baseAmount: purchase)
        ])
        await #expect(throws: FinancialReportError.self) { try await workspace.post(draft) }
        #expect(workspace.book?.snapshot.revision == 1)
        draft.lines[0].cashFlow = PostingCashFlow(activity: .investing, cashMinorUnits: 4_000)
        try await workspace.save(draft)
        let reopened = LedgerWorkspaceModel(url: url, ledgerID: ledgerID)
        try await reopened.open()
        let saved = try #require(reopened.drafts.first)
        #expect(saved == draft)
        _ = try await reopened.post(saved, replacing: saved)
        let period = try AccountingPeriod(start: day, end: day)
        let cashFlow = try reopened.reports().cashFlowStatement(in: period)
        #expect(cashFlow.beginningCash == opening)
        #expect(cashFlow.investing.payments == purchase)
        #expect(cashFlow.endingCash.minorUnits == 8_000)
    }

    @Test func activeStoreAndPresentSidecarsAreExcludedFromSystemBackup() async throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store")
        let workspace = LedgerWorkspaceModel(url: url, ledgerID: LedgerID())
        try await workspace.open()
        try await workspace.create(currency: .usd)
        try await workspace.checkIntegrity()
        #expect(FileManager.default.fileExists(atPath: url.path))
        for suffix in ["", "-wal", "-shm"] {
            let file = URL(filePath: url.path + suffix)
            if FileManager.default.fileExists(atPath: file.path) {
                #expect(try file.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
                #if !targetEnvironment(simulator)
                let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
                #expect(attributes[.protectionKey] as? String == FileProtectionType.complete.rawValue)
                #endif
            }
        }
    }

    @Test func workspacePostsTWDInUSDBookAndRejectsAnUnexplainedResidual() async throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store")
        let workspace = LedgerWorkspaceModel(url: url, ledgerID: LedgerID())
        try await workspace.open()
        try await workspace.create(currency: .usd)
        let wallet = try #require(workspace.bookCurrencyAccounts.first { workspace.name($0.id) == String(localized: "Wallet") })
        let salary = try #require(workspace.bookCurrencyAccounts.first { workspace.name($0.id) == String(localized: "Salary") })
        let expense = try #require(workspace.bookCurrencyAccounts.first { workspace.name($0.id) == String(localized: "Other expenses") })
        let taiwanCash = AccountID()
        try await workspace.addAccount(id: taiwanCash, name: "TWD wallet", type: .asset, role: .posting,
                                       parent: nil, cash: true, currency: .twd)
        #expect(!workspace.bookCurrencyAccounts.contains { $0.id == taiwanCash })
        let day = try AccountingDate(key: 20_251_231)
        let amount = Money(minorUnits: 100_000, currency: .twd)
        let rate = try WorkspaceAmount.rate("0.03125", locale: Locale(identifier: "en_US"))
        let bad = FXTransaction(date: day, action: .buy, account: taiwanCash, counterpart: wallet.id, amount: amount,
                                rate: rate, actualBaseAmount: Money(minorUnits: 3126, currency: .usd))
        await #expect(throws: FXError.conversionMismatch) { try await workspace.commitFX(bad) }
        #expect(workspace.book?.snapshot.revision == 0)
        let buy = FXTransaction(date: day, action: .buy, account: taiwanCash, counterpart: wallet.id, amount: amount, rate: rate,
                                fee: .init(cashAccount: wallet.id, expenseAccount: expense.id, amount: Money(minorUnits: 100, currency: .usd)))
        try await workspace.commitFX(buy)
        let sale = FXTransaction(date: day, action: .sell, account: taiwanCash, counterpart: wallet.id, amount: amount,
                                 rate: try WorkspaceAmount.rate("0.032", locale: Locale(identifier: "en_US")), gainLoss: salary.id)
        try await workspace.commitFX(sale)
        let reports = try workspace.reports()
        let period = try AccountingPeriod(start: day, end: day)
        #expect(try reports.foreignExchange(in: period).realized.minorUnits == 75)
        #expect(try reports.cashFlowStatement(in: period).operating.net.minorUnits == -100)
        #expect(try reports.cashFlowStatement(in: period).endingCash.minorUnits == -25)
    }

    @Test func amountInputRejectsTrailingTextAndUnsupportedPrecision() throws {
        let locale = Locale(identifier: "en_US")
        #expect(try WorkspaceAmount.parse("12.30", currency: .usd, locale: locale).minorUnits == 1230)
        #expect(try WorkspaceAmount.parse("12,30", currency: .twd, locale: Locale(identifier: "fr_FR")).minorUnits == 1230)
        #expect(throws: WorkspaceError.self) { try WorkspaceAmount.parse("12.30USD", currency: .usd, locale: locale) }
        #expect(throws: MoneyError.self) { try WorkspaceAmount.parse("12.301", currency: .usd, locale: locale) }
        #expect(throws: MoneyError.self) {
            try WorkspaceAmount.parse("12.3000000000000000000000000000000000000001", currency: .usd, locale: locale)
        }
    }

    private func line(_ account: AccountID, _ side: LedgerDomain.PostingSide, _ units: Int64) -> PostingDraft {
        let amount = Money(minorUnits: units, currency: .twd)
        return PostingDraft(id: PostingDraftID(), accountID: account, side: side, originalAmount: amount, baseAmount: amount)
    }
}
