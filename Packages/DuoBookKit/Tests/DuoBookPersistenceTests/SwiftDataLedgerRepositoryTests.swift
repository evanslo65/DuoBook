import DuoBookApplication
@testable import DuoBookPersistence
import FinancialCore
import FinancialReporting
import Foundation
import LedgerDomain
import SwiftData
import Testing

struct SwiftDataLedgerRepositoryTests {
    @Test func reopeningRestoresJournalReportsAuditAndIdempotentCorrections() async throws {
        let fixture = try Fixture()
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store")
        let receipts = try await populate(url, fixture: fixture)

        let reopened = try await SwiftDataLedgerRepository(url: url)
        let loaded = try await reopened.load(fixture.chart.ledgerID)
        let audit = try await reopened.auditTrail(for: fixture.chart.ledgerID)
        #expect(loaded.snapshot.revision == 3)
        #expect(loaded.snapshot.entries == receipts.flatMap(\.entries))
        #expect(audit.map(\.revision) == [1, 2, 3])
        #expect(audit.map(\.kind) == [.opening, .post, .correction])

        let reports = try LedgerReports(snapshot: loaded.snapshot, chart: loaded.chart)
        let period = try AccountingPeriod(start: fixture.day, end: fixture.day)
        #expect(try reports.incomeStatement(in: period).expenses.minorUnits == 130)
        #expect(try reports.cashFlowStatement(in: period).beginningCash.minorUnits == 1_000)
        #expect(try reports.cashFlowStatement(in: period).endingCash.minorUnits == 870)
        #expect(try await reopened.commit(fixture.correction, to: fixture.chart.ledgerID) == receipts.last)
        #expect(try await reopened.load(fixture.chart.ledgerID).snapshot == loaded.snapshot)
        #expect(try await reopened.auditTrail(for: fixture.chart.ledgerID) == audit)
    }

    @Test func failedSaveRollsBackTheOperationAuditAndRevisionBeforeReopen() async throws {
        let fixture = try Fixture()
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store")
        let failing = try await SwiftDataLedgerRepository(url: url, fault: { stage in
            if stage == .beforeSave { throw InjectedFailure.failure }
        })
        try await failing.create(chart: fixture.chart, baseCurrency: .twd)
        await #expect(throws: InjectedFailure.failure) {
            try await failing.commit(fixture.opening, to: fixture.chart.ledgerID)
        }
        #expect(try await failing.load(fixture.chart.ledgerID).snapshot.entries.isEmpty)

        let reopened = try await SwiftDataLedgerRepository(url: url)
        #expect(try await reopened.load(fixture.chart.ledgerID).snapshot.revision == 0)
        #expect(try await reopened.auditTrail(for: fixture.chart.ledgerID).isEmpty)
        #expect(try await reopened.commit(fixture.opening, to: fixture.chart.ledgerID).revision == 1)
    }

    @Test func failedCorrectionLeavesBothEntriesAndTheirAuditUncommitted() async throws {
        let fixture = try Fixture()
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store")
        let initial = try await SwiftDataLedgerRepository(url: url)
        try await initial.create(chart: fixture.chart, baseCurrency: .twd)
        _ = try await initial.commit(fixture.opening, to: fixture.chart.ledgerID)
        _ = try await initial.commit(fixture.expense, to: fixture.chart.ledgerID)
        let before = try await initial.load(fixture.chart.ledgerID).snapshot
        let audit = try await initial.auditTrail(for: fixture.chart.ledgerID)
        let failing = try await SwiftDataLedgerRepository(url: url, fault: { stage in
            if stage == .beforeSave { throw InjectedFailure.failure }
        })
        await #expect(throws: InjectedFailure.failure) {
            try await failing.commit(fixture.correction, to: fixture.chart.ledgerID)
        }
        let reopened = try await SwiftDataLedgerRepository(url: url)
        #expect(try await reopened.load(fixture.chart.ledgerID).snapshot == before)
        #expect(try await reopened.auditTrail(for: fixture.chart.ledgerID) == audit)
        let receipt = try await reopened.commit(fixture.correction, to: fixture.chart.ledgerID)
        #expect(receipt.revision == 3)
        #expect(receipt.entries.count == 2)
    }

    @Test func lostAcknowledgmentCanBeRetriedAfterReopening() async throws {
        let fixture = try Fixture()
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store")
        let failing = try await SwiftDataLedgerRepository(url: url, fault: { stage in
            if stage == .afterSave { throw InjectedFailure.failure }
        })
        try await failing.create(chart: fixture.chart, baseCurrency: .twd)
        await #expect(throws: InjectedFailure.failure) {
            try await failing.commit(fixture.opening, to: fixture.chart.ledgerID)
        }

        let reopened = try await SwiftDataLedgerRepository(url: url)
        let receipt = try await reopened.commit(fixture.opening, to: fixture.chart.ledgerID)
        #expect(receipt.revision == 1)
        #expect(try await reopened.auditTrail(for: fixture.chart.ledgerID).count == 1)
        #expect(try await reopened.load(fixture.chart.ledgerID).snapshot.entries == receipt.entries)
    }

    @Test func concurrentWritersDoNotCommitTwoRevisionsForTheSameOperation() async throws {
        let fixture = try Fixture()
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store")
        let first = try await SwiftDataLedgerRepository(url: url)
        try await first.create(chart: fixture.chart, baseCurrency: .twd)
        let second = try await SwiftDataLedgerRepository(url: url)
        async let firstReceipt = first.commit(fixture.opening, to: fixture.chart.ledgerID)
        async let secondReceipt = second.commit(fixture.opening, to: fixture.chart.ledgerID)
        let (a, b) = try await (firstReceipt, secondReceipt)
        #expect(a == b)
        #expect(try await first.auditTrail(for: fixture.chart.ledgerID).count == 1)
        #expect(try await second.load(fixture.chart.ledgerID).snapshot.revision == 1)
    }

    @Test func syntheticVersionOneStoreMigratesAndReopensWithAuditAndIdenticalBalances() async throws {
        let fixture = try Fixture()
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let source = folder.appending(path: "v1.store")
        let copy = folder.appending(path: "copy.store")
        try writeVersionOne(source, fixture: fixture)
        try copyClosedStore(from: source, to: copy)

        try await verifyMigration(copy, fixture: fixture)
        try await verifyMigration(copy, fixture: fixture)
        let original = try versionOneContainer(at: source)
        #expect(try ModelContext(original).fetchCount(FetchDescriptor<StoredOperation>()) == 2)
    }

    @Test func migratedCopyRejectsMalformedOperationIdentityAndPreservesSource() async throws {
        let fixture = try Fixture()
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let source = folder.appending(path: "invalid-v1.store")
        let copy = folder.appending(path: "copy.store")
        try writeVersionOne(source, fixture: fixture, duplicateIdentity: true)
        try copyClosedStore(from: source, to: copy)
        let migrated = try await SwiftDataLedgerRepository(url: copy)

        await #expect(throws: LedgerStorageError.inconsistentRecords(fixture.chart.ledgerID)) {
            try await migrated.load(fixture.chart.ledgerID)
        }
        let original = try versionOneContainer(at: source)
        let rows = try ModelContext(original).fetch(FetchDescriptor<StoredOperation>())
        #expect(rows.count == 2)
        #expect(Set(rows.map(\.id)).count == 1)
    }

    @Test func failedPromotionKeepsTheDraftAndSuccessfulPromotionRemovesItAtomically() async throws {
        let fixture = try Fixture()
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store")
        let initial = try await SwiftDataLedgerRepository(url: url)
        try await initial.create(chart: fixture.chart, baseCurrency: .twd)
        _ = try await initial.commit(fixture.opening, to: fixture.chart.ledgerID)
        guard case .post(let entry) = fixture.expense else {
            Issue.record("Expected a posting fixture")
            return
        }
        let draft = JournalDraft(
            id: JournalDraftID(), ledgerID: entry.ledgerID, effectiveDate: entry.effectiveDate, memo: entry.memo,
            lines: entry.postings.map {
                PostingDraft(id: PostingDraftID(), accountID: $0.accountID, side: $0.side,
                             originalAmount: $0.originalAmount, baseAmount: $0.baseAmount)
            }
        )
        var incomplete = draft
        incomplete.lines[0].side = nil
        try await initial.saveDraft(incomplete)
        let failing = try await SwiftDataLedgerRepository(url: url, fault: { stage in
            if stage == .beforeSave { throw InjectedFailure.failure }
        })
        #expect(try await failing.drafts(for: entry.ledgerID) == [incomplete])
        await #expect(throws: LedgerStorageError.draftDoesNotMatchEntry(draft.id)) {
            try await failing.promote(incomplete, as: entry)
        }
        try await initial.saveDraft(draft)
        await #expect(throws: InjectedFailure.failure) {
            try await failing.promote(draft, as: entry)
        }

        let reopened = try await SwiftDataLedgerRepository(url: url)
        #expect(try await reopened.drafts(for: entry.ledgerID) == [draft])
        #expect(try await reopened.load(entry.ledgerID).snapshot.revision == 1)
        let result = try await reopened.promote(draft, as: entry)
        #expect(result.revision == 2)
        #expect(try await reopened.drafts(for: entry.ledgerID).isEmpty)
        #expect(try await reopened.promote(draft, as: entry) == result)
        #expect(try await reopened.auditTrail(for: entry.ledgerID).count == 2)
    }

    @Test func staleDraftCannotReplaceAnEditedDraft() async throws {
        let fixture = try Fixture()
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store")
        let store = try await SwiftDataLedgerRepository(url: url)
        try await store.create(chart: fixture.chart, baseCurrency: .twd)
        guard case .post(let entry) = fixture.expense else {
            Issue.record("Expected a posting fixture")
            return
        }
        let original = JournalDraft(
            id: JournalDraftID(), ledgerID: entry.ledgerID, effectiveDate: entry.effectiveDate, memo: entry.memo,
            lines: entry.postings.map {
                PostingDraft(id: PostingDraftID(), accountID: $0.accountID, side: $0.side,
                             originalAmount: $0.originalAmount, baseAmount: $0.baseAmount)
            }
        )
        try await store.saveDraft(original)
        var edited = original
        edited.memo = "A newer draft"
        try await store.saveDraft(edited)
        await #expect(throws: LedgerStorageError.draftChanged(original.id)) {
            try await store.promote(original, as: entry)
        }
        #expect(try await store.drafts(for: entry.ledgerID) == [edited])
        #expect(try await store.load(entry.ledgerID).snapshot.revision == 0)
    }

    private func populate(_ url: URL, fixture: Fixture) async throws -> [LedgerCommit] {
        let repository = try await SwiftDataLedgerRepository(url: url)
        try await repository.create(chart: fixture.chart, baseCurrency: .twd)
        var receipts: [LedgerCommit] = []
        for command in [fixture.opening, fixture.expense, fixture.correction] {
            receipts.append(try await repository.commit(command, to: fixture.chart.ledgerID))
        }
        return receipts
    }

    private func verifyMigration(_ url: URL, fixture: Fixture) async throws {
        let repository = try await SwiftDataLedgerRepository(url: url)
        let loaded = try await repository.load(fixture.chart.ledgerID)
        let audit = try await repository.auditTrail(for: fixture.chart.ledgerID)
        let reference = InMemoryLedger(chart: fixture.chart, baseCurrency: .twd)
        _ = try await fixture.opening.apply(to: reference)
        _ = try await fixture.expense.apply(to: reference)
        #expect(loaded.snapshot == (await reference.snapshot()))
        #expect(loaded.snapshot.revision == 2)
        #expect(loaded.snapshot.entries.map(\.operationID) == [fixture.opening.operationID, fixture.expense.operationID])
        #expect(loaded.snapshot.debitPositiveBalances[fixture.cash.id]?.minorUnits == 900)
        #expect(audit.map(\.revision) == [1, 2])
        #expect(audit.map(\.recordedAt) == [Date(timeIntervalSince1970: 100), Date(timeIntervalSince1970: 200)])
        let report = try LedgerReports(snapshot: loaded.snapshot, chart: loaded.chart)
        let period = try AccountingPeriod(start: fixture.day, end: fixture.day)
        #expect(try report.cashFlowStatement(in: period).endingCash.minorUnits == 900)
    }

    private func writeVersionOne(_ url: URL, fixture: Fixture, duplicateIdentity: Bool = false) throws {
        let container = try versionOneContainer(at: url)
        let context = ModelContext(container)
        let ledgerID = fixture.chart.ledgerID.rawValue
        context.insert(StoredBook(id: ledgerID, currency: Currency.twd.rawValue,
                                  chart: try StorageCodec.encode(StoredChart(fixture.chart)), revision: 2))
        for (index, command) in [fixture.opening, fixture.expense].enumerated() {
            let revision = Int64(index + 1)
            context.insert(StoredOperation(
                ledgerID: ledgerID, id: (duplicateIdentity ? fixture.opening.operationID : command.operationID).rawValue,
                revision: revision,
                kind: command.kind.rawValue, payload: try StorageCodec.encode(StoredCommand(command)),
                recordedAt: Date(timeIntervalSince1970: Double(revision * 100))
            ))
        }
        try context.save()
    }

    private func copyClosedStore(from source: URL, to destination: URL) throws {
        try FileManager.default.copyItem(at: source, to: destination)
        for suffix in ["-wal", "-shm"] {
            let original = URL(fileURLWithPath: source.path + suffix)
            if FileManager.default.fileExists(atPath: original.path) {
                try FileManager.default.copyItem(at: original, to: URL(fileURLWithPath: destination.path + suffix))
            }
        }
    }

    private func versionOneContainer(at url: URL) throws -> ModelContainer {
        let schema = Schema(versionedSchema: LedgerSchemaV1.self)
        return try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none),
        ])
    }
}

private enum InjectedFailure: Error, Equatable { case failure }

private struct Fixture {
    let chart: ChartOfAccounts
    let day: AccountingDate
    let cash: LedgerAccount
    let opening: LedgerCommand
    let expense: LedgerCommand
    let correction: LedgerCommand

    init() throws {
        let id = LedgerID()
        let cash = LedgerAccount(id: AccountID(), ledgerID: id, classification: AccountClassification(type: .asset),
                                 role: .posting, isCash: true)
        let equity = LedgerAccount(id: AccountID(), ledgerID: id, classification: AccountClassification(type: .equity),
                                   role: .posting)
        let expense = LedgerAccount(id: AccountID(), ledgerID: id, classification: AccountClassification(type: .expense),
                                     role: .posting)
        let chart = try ChartOfAccounts(ledgerID: id, accounts: [cash, equity, expense])
        let day = try AccountingDate(year: 2025, month: 1, day: 1)
        func entry(_ units: Int64, operation: OperationID) throws -> JournalEntry {
            let money = Money(minorUnits: units, currency: .twd)
            let postings = try [(expense.id, PostingSide.debit), (cash.id, .credit)].map { account, side in
                try Posting(id: PostingID(), ledgerID: id, accountID: account, side: side,
                            originalAmount: money, baseAmount: money, ledgerCurrency: .twd, chart: chart,
                            cashFlow: account == expense.id ? PostingCashFlow(activity: .operating) : nil)
            }
            return try JournalEntry(id: JournalEntryID(), operationID: operation, ledgerID: id, effectiveDate: day,
                                    baseCurrency: .twd, memo: "Synthetic expense", postings: postings, chart: chart)
        }
        self.chart = chart
        self.day = day
        self.cash = cash
        self.opening = .opening(OpeningPositions(
            id: JournalEntryID(), operationID: OperationID(), effectiveDate: day,
            positions: [OpeningPosition(postingID: PostingID(), accountID: cash.id,
                                        amount: Money(minorUnits: 1_000, currency: .twd))],
            equityAccountID: equity.id, equityPostingID: PostingID()
        ))
        let original = try entry(100, operation: OperationID())
        self.expense = .post(original)
        let operation = OperationID()
        self.correction = .correction(JournalCorrection(
            originalEntryID: original.id, reversalEntryID: JournalEntryID(), operationID: operation, effectiveDate: day,
            reversalPostingIDs: [PostingID(), PostingID()], replacement: try entry(130, operation: operation)
        ))
    }
}
