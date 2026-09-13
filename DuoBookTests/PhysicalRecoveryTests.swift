#if os(iOS) && !targetEnvironment(simulator) && !DEBUG
import DuoBookApplication
import DuoBookPersistence
import FinancialCore
import Foundation
import LedgerDomain
import Testing

struct PhysicalRecoveryTests {
    private struct Fixture: Codable {
        let backup: Data
        let password: String
        let ledgerID: LedgerID
        let cash: AccountID
        let rows: [UUID]
    }

    private var transferURL: URL {
        URL.cachesDirectory.appending(path: "DuoBook-Release-Recovery-Fixture.json")
    }

    @Test func exportSyntheticDeviceBackup() async throws {
        let folder = try temporaryWorkspace()
        defer { try? FileManager.default.removeItem(at: folder) }
        let repository = try await SwiftDataLedgerRepository(protectedURL: folder.appending(path: "Synthetic.store"))
        let ledgerID = LedgerID()
        let cash = LedgerDomain.LedgerAccount(id: AccountID(), ledgerID: ledgerID, classification: .init(type: .asset),
                                 role: .posting, isCash: true)
        let income = LedgerDomain.LedgerAccount(id: AccountID(), ledgerID: ledgerID, classification: .init(type: .income), role: .posting)
        let chart = try ChartOfAccounts(ledgerID: ledgerID, accounts: [cash, income])
        try await repository.create(chart: chart, baseCurrency: .usd)
        let profile = ImportProfile(name: "Recovery fixture", delimiter: .comma, dateColumn: "Date", amountColumn: "Amount",
                                    account: cash.id, inflowAccount: income.id, outflowAccount: income.id)
        let data = Data("Date,Amount\n2026-01-01,12.34\n2026-01-02,0.02\n".utf8)
        let session = try await repository.stageImport(data, source: "synthetic.csv", profile: profile, in: ledgerID)
        let approved = try #require(session.rows.first)
        _ = try await repository.applyImport(session.id, decisions: [approved.id: .post], in: ledgerID)

        let password = UUID().uuidString
        let backup = try await repository.encryptedBackup(of: ledgerID, password: password)
        let fixture = Fixture(backup: backup, password: password, ledgerID: ledgerID, cash: cash.id, rows: session.rows.map(\.id))
        try JSONEncoder().encode(fixture).write(to: transferURL, options: [.atomic, .completeFileProtection])
    }

    @Test func restoreTransferredSyntheticDeviceBackup() async throws {
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: transferURL))
        defer { try? FileManager.default.removeItem(at: transferURL) }
        let folder = try temporaryWorkspace()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = folder.appending(path: "Recovered.store")
        let repository = try await SwiftDataLedgerRepository(protectedURL: store)
        let ledgerID = fixture.ledgerID
        await #expect(throws: LedgerRecoveryError.authenticationFailed) {
            try await repository.prepareRestore(fixture.backup, password: UUID().uuidString, ledgerID: ledgerID)
        }
        var damaged = fixture.backup
        damaged[damaged.index(before: damaged.endIndex)] ^= 1
        await #expect(throws: LedgerRecoveryError.authenticationFailed) {
            try await repository.prepareRestore(damaged, password: fixture.password, ledgerID: ledgerID)
        }
        await #expect(throws: LedgerStorageError.ledgerNotFound(ledgerID)) {
            try await repository.load(ledgerID)
        }

        let recovery = try await repository.prepareRestore(fixture.backup, password: fixture.password, ledgerID: ledgerID)
        try await repository.restore(recovery)
        let reopened = try await SwiftDataLedgerRepository(protectedURL: store)
        try await reopened.checkIntegrity(of: ledgerID)
        let book = try await reopened.load(ledgerID)
        let imported = try #require(book.portability.sessions.first)
        let approved = try #require(fixture.rows.first)
        #expect(book.snapshot.revision == 1)
        #expect(book.snapshot.debitPositiveBalances[fixture.cash] == Money(minorUnits: 1_234, currency: .usd))
        #expect(imported.rows.map(\.id) == fixture.rows)
        #expect(imported.decisions == [approved: .post])
    }

    private func temporaryWorkspace() throws -> URL {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
}
#endif
