import DuoBookApplication
@testable import DuoBookPersistence
import FinancialCore
import Foundation
import LedgerDomain
import Testing

struct LedgerRecoveryTests {
    private enum Failure: Error { case beforeSave }
    @Test func encryptedBackupRestoresAcrossStoresAndRejectsInvalidInputs() async throws {
        let source = try await repository()
        let target = try await repository()
        let fixture = try await populate(source)
        let password = "fixture backup phrase"
        let backup = try await source.encryptedBackup(of: fixture.id, password: password)
        #expect(backup.range(of: Data("Sensitive fixture memo".utf8)) == nil)
        #expect(try await source.encryptedBackup(of: fixture.id, password: password) != backup)
        let payload = try BackupEncryption.open(backup, password: password)
        let archive = try StorageCodec.decode(LedgerArchive.self, from: payload)
        let malformed = LedgerArchive(version: archive.version, ledgerID: archive.ledgerID, currency: archive.currency,
                                      chart: archive.chart, revision: archive.revision + 1, operations: archive.operations,
                                      audit: archive.audit, drafts: archive.drafts)
        let authenticatedInvalid = try BackupEncryption.seal(StorageCodec.encode(malformed), password: password)
        await #expect(throws: LedgerRecoveryError.integrityFailed) {
            try await target.prepareRestore(authenticatedInvalid, password: password, ledgerID: fixture.id)
        }
        var unsupported = backup
        unsupported[unsupported.index(unsupported.startIndex, offsetBy: 7)] = 2
        await #expect(throws: LedgerRecoveryError.unsupportedVersion) {
            try await target.prepareRestore(unsupported, password: password, ledgerID: fixture.id)
        }
        var damaged = backup
        damaged[damaged.index(before: damaged.endIndex)] ^= 1
        await #expect(throws: LedgerRecoveryError.authenticationFailed) {
            try await target.prepareRestore(damaged, password: password, ledgerID: fixture.id)
        }
        await #expect(throws: LedgerRecoveryError.authenticationFailed) {
            try await target.prepareRestore(backup, password: "incorrect", ledgerID: fixture.id)
        }

        let preview = try await target.prepareRestore(backup, password: password, ledgerID: fixture.id)
        #expect(preview.entryCount == 1)
        #expect(preview.draftCount == 1)
        try await target.restore(preview)
        let restored = try await target.load(fixture.id)
        #expect(restored.snapshot == fixture.book.snapshot)
        #expect(restored.accountNames == fixture.book.accountNames)
        #expect(try await target.auditTrail(for: fixture.id) == source.auditTrail(for: fixture.id))
        #expect(try await target.drafts(for: fixture.id) == source.drafts(for: fixture.id))
    }

    @Test func replacementGuardsAgainstStaleReviewsAndRecoversAfterAFailedSave() async throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store")
        let target = try await SwiftDataLedgerRepository(url: url)
        let source = try await repository()
        let original = try await populate(target)
        let incoming = try await populate(source, id: original.id)
        let password = "another fixture password"
        let backup = try await source.encryptedBackup(of: original.id, password: password)
        let preview = try await target.prepareRestore(backup, password: password, ledgerID: original.id)
        let laterDraft = JournalDraft(id: JournalDraftID(), ledgerID: original.id, memo: "Saved after preview")
        try await target.saveDraft(laterDraft)
        await #expect(throws: LedgerRecoveryError.ledgerChanged) { try await target.restore(preview) }
        let recovery = target.recoveryURL
        #expect(!FileManager.default.fileExists(atPath: recovery.path))

        let failing = try await SwiftDataLedgerRepository(url: url, fault: { stage in
            if stage == .beforeSave { throw Failure.beforeSave }
        })
        let current = try await failing.prepareRestore(backup, password: password, ledgerID: original.id)
        await #expect(throws: Failure.beforeSave) { try await failing.restore(current) }
        let reopened = try await SwiftDataLedgerRepository(url: url)
        #expect(try await reopened.load(original.id).snapshot == original.book.snapshot)
        #expect(try await reopened.drafts(for: original.id).contains(laterDraft))
        try await reopened.restore(current)
        let activated = try await SwiftDataLedgerRepository(url: url)
        #expect(try await activated.load(original.id).snapshot == incoming.book.snapshot)

        let standalone = try await repository()
        let previous = try await standalone.prepareRestore(Data(contentsOf: recovery), password: password, ledgerID: original.id)
        try await standalone.restore(previous)
        #expect(try await standalone.load(original.id).snapshot == original.book.snapshot)
        #expect(try await standalone.drafts(for: original.id).contains(laterDraft))
    }

    @Test func csvPreservesExactAmountsAndNeutralizesSpreadsheetFormulas() async throws {
        let source = try await repository()
        let fixture = try await populate(source)
        let csv = LedgerCSV.postings(in: fixture.book)
        #expect(csv.hasPrefix("Date,Entry ID,Operation ID,Kind,Linked Entry ID,"))
        #expect(csv.contains("\"'=1+1, \"\"wallet\"\"\""))
        #expect(csv.contains(",12.34,USD,12.34,USD,"))
        #expect(csv.contains("Sensitive fixture memo"))
        #expect(!csv.contains("Unposted draft"))
    }

    private func repository() async throws -> SwiftDataLedgerRepository {
        try await SwiftDataLedgerRepository(url: URL.temporaryDirectory.appending(path: "\(UUID()).store"))
    }

    private func populate(_ repository: SwiftDataLedgerRepository, id: LedgerID = LedgerID()) async throws -> (id: LedgerID, book: LedgerBook) {
        let cash = LedgerAccount(id: AccountID(), ledgerID: id, classification: .init(type: .asset), role: .posting, isCash: true)
        let income = LedgerAccount(id: AccountID(), ledgerID: id, classification: .init(type: .income), role: .posting)
        let chart = try ChartOfAccounts(ledgerID: id, accounts: [cash, income])
        try await repository.create(chart: chart, baseCurrency: .usd, accountNames: [cash.id: "=1+1, \"wallet\""])
        let amount = Money(minorUnits: 1234, currency: .usd)
        let day = try AccountingDate(key: 20_261_222)
        let lines = try [(cash.id, PostingSide.debit), (income.id, .credit)].map { account, side in
            try Posting(id: PostingID(), ledgerID: id, accountID: account, side: side,
                        originalAmount: amount, baseAmount: amount, ledgerCurrency: .usd, chart: chart)
        }
        let entry = try JournalEntry(id: JournalEntryID(), operationID: OperationID(), ledgerID: id, effectiveDate: day,
                                     baseCurrency: .usd, memo: "Sensitive fixture memo", postings: lines, chart: chart)
        _ = try await repository.commit(.post(entry), to: id)
        try await repository.saveDraft(JournalDraft(id: JournalDraftID(), ledgerID: id, memo: "Unposted draft"))
        return (id, try await repository.load(id))
    }
}
