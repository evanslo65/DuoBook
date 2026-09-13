#if os(iOS) && !targetEnvironment(simulator) && !DEBUG
import Darwin
import DuoBookApplication
import DuoBookPersistence
import FinancialCore
import Foundation
import LedgerDomain
import Testing

struct PhysicalImportTests {
    @Test func statementImportStaysUnder250MB() async throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        let source = folder.appending(path: "DuoBook-Device-100k.csv")
        try writeStatement(to: source)
        let store = folder.appending(path: "Benchmark.store")
        let ledgerID = LedgerID()
        let bank = LedgerDomain.LedgerAccount(id: AccountID(), ledgerID: ledgerID, classification: .init(type: .asset),
                                 role: .posting, isCash: true)
        let salary = LedgerDomain.LedgerAccount(id: AccountID(), ledgerID: ledgerID, classification: .init(type: .income), role: .posting)
        let expense = LedgerDomain.LedgerAccount(id: AccountID(), ledgerID: ledgerID, classification: .init(type: .expense), role: .posting)
        let chart = try ChartOfAccounts(ledgerID: ledgerID, accounts: [bank, salary, expense])
        let profile = ImportProfile(name: "Device fixture", delimiter: .comma, dateColumn: "Date", amountColumn: "Amount",
                                    memoColumn: "Memo", identityColumn: "Ref", account: bank.id,
                                    inflowAccount: salary.id, outflowAccount: expense.id)

        try reportFootprint("baseline")
        let firstPosting = try await importAndExport(source: source, store: store, chart: chart, profile: profile)
        let reopened = try await SwiftDataLedgerRepository(protectedURL: store)
        let book = try await reopened.load(ledgerID)
        let session = try #require(book.portability.sessions.first)
        #expect(book.snapshot.revision == 500)
        #expect(book.snapshot.debitPositiveBalances[bank.id] == Money(minorUnits: 12_575_000, currency: .usd))
        #expect(book.snapshot.debitPositiveBalances[salary.id] == Money(minorUnits: -12_575_000, currency: .usd))
        #expect(session.rows.count == 100_000)
        #expect(session.decisions.count == 500)
        #expect(session.rows.last?.matches == [firstPosting])

        let peak = try reportFootprint("reopen")
        #expect(peak < 250_000_000)
    }

    private func importAndExport(source: URL, store: URL, chart: ChartOfAccounts,
                                 profile: ImportProfile) async throws -> PostingID {
        let ledgerID = chart.ledgerID
        let repository = try await SwiftDataLedgerRepository(protectedURL: store)
        try await repository.create(chart: chart, baseCurrency: .usd)
        let selection = try await stage(source: source, repository: repository, profile: profile, ledgerID: ledgerID)
        try reportFootprint("stage")

        let reviewed = try await repository.applyImport(selection.id, decisions: selection.decisions, in: ledgerID).decisions.count
        #expect(reviewed == 500)
        try reportFootprint("apply")

        let candidates = try await repository.refreshImport(selection.id, in: ledgerID).rows.last?.matches
        #expect(candidates == [selection.firstPosting])
        try reportFootprint("refresh")

        try await export(repository: repository, ledgerID: ledgerID, to: store.deletingLastPathComponent().appending(path: "Export.json"))
        try reportFootprint("export")
        return selection.firstPosting
    }

    private func stage(source: URL, repository: SwiftDataLedgerRepository, profile: ImportProfile,
                       ledgerID: LedgerID) async throws -> (id: UUID, decisions: [UUID: ImportDecision], firstPosting: PostingID) {
        #expect(try DelimitedImport.columns(in: source, delimiter: .comma, encoding: .unicode) == ["Date", "Amount", "Memo", "Ref"])
        let session = try await repository.stageImport(from: source, profile: profile, in: ledgerID)
        #expect(session.rows.count == 100_000)
        #expect(session.rows.allSatisfy { $0.error == nil })
        let selected = session.rows.prefix(500)
        #expect(selected.allSatisfy { !$0.requiresReview && $0.postingError == nil })
        let first = try #require(selected.first)
        return (session.id, Dictionary(uniqueKeysWithValues: selected.map { ($0.id, .post) }), first.primaryPostingID)
    }

    private func export(repository: SwiftDataLedgerRepository, ledgerID: LedgerID, to url: URL) async throws {
        let data = try await repository.nativeJSON(of: ledgerID)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        #expect(try url.resourceValues(forKeys: [.fileSizeKey]).fileSize == data.count)
        #expect(data.count > 30_000_000)
    }

    private func writeStatement(to url: URL) throws {
        try Data("Date,Amount,Memo,Ref\n".utf8).write(to: url, options: .completeFileProtection)
        let file = try FileHandle(forWritingTo: url)
        defer { try? file.close() }
        try file.seekToEnd()
        for start in stride(from: 0, to: 100_000, by: 500) {
            var page = Data()
            for index in start..<(start + 500) {
                let (day, dollars) = index < 500 ? ("2026-01-01", index + 2) : ("2026-01-02", 2)
                page.append(contentsOf: "\(day),\(dollars).00,Synthetic deposit,\(index)\n".utf8)
            }
            try file.write(contentsOf: page)
        }
    }

    @discardableResult
    private func reportFootprint(_ phase: String) throws -> Int64 {
        var info = task_vm_info_data_t()
        let capacity = MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size
        var count = mach_msg_type_number_t(capacity)
        let status = withUnsafeMutablePointer(to: &info) { infoPointer in
            infoPointer.withMemoryRebound(to: integer_t.self, capacity: capacity) { values in
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), values, &count)
            }
        }
        try #require(status == KERN_SUCCESS)
        try #require(info.ledger_phys_footprint_peak > 0)
        print("DUOBOOK_DEVICE_MEMORY phase=\(phase) footprintBytes=\(info.phys_footprint) peakBytes=\(info.ledger_phys_footprint_peak)")
        return info.ledger_phys_footprint_peak
    }
}
#endif
