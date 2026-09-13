import Compression
import CoreGraphics
import DuoBookApplication
@testable import DuoBookPersistence
import FinancialCore
import Foundation
import LedgerDomain
import Testing

struct PortabilityTests {
    @Test func stagedRowsRequireReviewAndApprovedSubsetSurvivesFullRestore() async throws {
        let ledger = LedgerID()
        let bank = LedgerAccount(id: AccountID(), ledgerID: ledger, classification: .init(type: .asset), role: .posting, isCash: true)
        let expense = LedgerAccount(id: AccountID(), ledgerID: ledger, classification: .init(type: .expense), role: .posting)
        let chart = try ChartOfAccounts(ledgerID: ledger, accounts: [bank, expense])
        let repo = try await SwiftDataLedgerRepository(url: URL.temporaryDirectory.appending(path: "\(UUID()).store"))
        try await repo.create(chart: chart, baseCurrency: .usd)
        let profile = ImportProfile(name: "Bank", delimiter: .tab, dateColumn: "Day", amountColumn: "Net",
                                    memoColumn: "Memo", account: bank.id, inflowAccount: expense.id, outflowAccount: expense.id)
        let file = Data("Memo\tNet\tDay\r\n\"Cafe\nreceipt\"\t-12.50\t2026-01-02\r\n\"Cafe\nreceipt\"\t-12.50\t2026-01-02\r\nbad\t-1oops\t2026-01-02\r\n".utf8)
        let session = try await repo.stageImport(file, source: "bank.tsv", profile: profile, in: ledger)
        #expect(session.rows.count == 3)
        #expect(session.rows[0].memo == "Cafe\nreceipt")
        #expect(session.rows[0].requiresReview)
        #expect(session.rows[2].error != nil)
        #expect(try await repo.load(ledger).snapshot.revision == 0)
        let decisions: [UUID: ImportDecision] = [session.rows[0].id: .post, session.rows[1].id: .exclude]
        let applied = try await repo.applyImport(session.id, decisions: decisions, in: ledger)
        #expect(try await repo.applyImport(session.id, decisions: decisions, in: ledger) == applied)
        let book = try await repo.load(ledger)
        #expect(book.snapshot.revision == 1)
        let posting = try #require(book.snapshot.entries.first?.postings.first)
        #expect(posting.originalAmount.minorUnits == 1250)
        let date = try AccountingDate(key: 20260102)
        let statement = StatementReconciliation(account: bank.id, start: date, end: date,
            opening: Money(minorUnits: 2000, currency: .usd), closing: Money(minorUnits: 750, currency: .usd),
            postings: [posting.id])
        let wrong = StatementReconciliation(account: bank.id, start: date, end: date,
            opening: statement.opening, closing: Money(minorUnits: 751, currency: .usd), postings: [posting.id])
        await #expect(throws: PortabilityError.unexplainedDifference) {
            try await repo.reconcile(wrong, in: ledger)
        }
        try await repo.reconcile(statement, in: ledger)
        let json = try await repo.nativeJSON(of: ledger)
        let restored = try await SwiftDataLedgerRepository(url: URL.temporaryDirectory.appending(path: "\(UUID()).store"))
        let plan = try await restored.prepareJSONRestore(json, recoveryPassword: "synthetic-test-passphrase", ledgerID: ledger)
        #expect(plan.importCount == 1)
        #expect(plan.reconciliationCount == 1)
        try await restored.restore(plan)
        let restoredBook = try await restored.load(ledger)
        #expect(restoredBook.snapshot == book.snapshot)
        #expect(restoredBook.portability.profiles == [profile])
        #expect(restoredBook.portability.sessions == [applied])
        #expect(restoredBook.portability.reconciliations.map(\.id) == [statement.id])
        await #expect(throws: PortabilityError.lockedStatement) {
            try await restored.reverseImport(session.id, rows: [session.rows[0].id], on: date, in: ledger)
        }
        await #expect(throws: PortabilityError.overlappingStatement) {
            try await restored.reconcile(StatementReconciliation(account: bank.id, start: date, end: date,
                opening: statement.opening, closing: statement.closing, postings: statement.postings), in: ledger)
        }
        #expect(try await restored.load(ledger).snapshot == book.snapshot)
        try await restored.reopenReconciliation(statement.id, in: ledger)
        try await restored.reverseImport(session.id, rows: [session.rows[0].id], on: date, in: ledger)
        try await restored.reverseImport(session.id, rows: [session.rows[0].id], on: date, in: ledger)
        let reversed = try await restored.load(ledger)
        #expect(reversed.portability.reconciliations.first?.reopenedAt != nil)
        #expect(reversed.snapshot.revision == 2)
        #expect(reversed.snapshot.debitPositiveBalances[bank.id]?.minorUnits == 0)
        let clear = try await restored.encryptedBackup(of: ledger, password: "synthetic-test-passphrase")
        let recovery = try await workspaceRepository()
        try await recovery.restore(recovery.prepareRestore(clear, password: "synthetic-test-passphrase", ledgerID: ledger))
        #expect(try await recovery.load(ledger).portability == reversed.portability)
    }

    @Test func sourceFormatsAndMalformedRecordsAreHandledExplicitly() throws {
        let profile = ImportProfile(name: "Localized", delimiter: .semicolon, dateColumn: "When",
            amountColumn: "Total", memoColumn: "Label", encoding: .unicode, dateFormat: .dayMonthYear,
            numberFormat: .decimalComma, positiveIsInflow: false, account: AccountID(),
            inflowAccount: AccountID(), outflowAccount: AccountID())
        let data = try #require("Label;When;Total\r\n\"市場; \"\"café\"\"\";31/12/2025;1.234,50\r\n".data(using: .utf16))
        let rows = try DelimitedImport.normalize(data, profile: profile, currency: .usd)
        #expect(rows.count == 1)
        #expect(rows.first?.date?.key == 20251231)
        #expect(rows.first?.movement?.minorUnits == -123450)
        #expect(rows.first?.memo == "市場; \"café\"")
        #expect(throws: PortabilityError.sourceFormatChanged) {
            try DelimitedImport.normalize(Data("Label;Day;Total".utf8), profile: profile, currency: .usd)
        }
        #expect(throws: PortabilityError.malformedRecord(2)) {
            try DelimitedImport.normalize(Data("Label;When;Total\n\"unfinished".utf8), profile: profile, currency: .usd)
        }
        #expect(throws: MoneyError.invalidAmount) { try ImportNumberFormat.decimalComma.parse("1.2,30", currency: .usd) }
        #expect(throws: MoneyError.unsupportedPrecision) { try ImportNumberFormat.decimalPoint.parse("1.001", currency: .usd) }
    }

    @Test func streamedFilesPreserveRecordsAcrossReadBoundariesAndRejectPartialStaging() async throws {
        let repo = try await workspaceRepository()
        let fixture = try await createLedger(in: repo)
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).csv")
        defer { try? FileManager.default.removeItem(at: url) }

        let prefix = "Day,Net,Memo\r\n2026-01-02,2,\""
        let memo = String(repeating: "x", count: 65_535 - prefix.utf8.count)
        let rows = prefix + memo + "\"\"市場\r\nend\"\r\n2026-01-03,-1,Next"
        try Data(rows.utf8).write(to: url)
        #expect(try DelimitedImport.columns(in: url, delimiter: .comma, encoding: .unicode) == ["Day", "Net", "Memo"])
        let session = try await repo.stageImport(from: url, profile: fixture.profile, in: fixture.ledger)
        #expect(session.rows.map(\.number) == [2, 3])
        #expect(session.rows.map(\.memo) == [memo + "\"市場\r\nend", "Next"])
        #expect(session.rows.map { $0.movement?.minorUnits } == [200, -100])

        let invalid = Data((rows + "\n2026-01-04,1,\"unfinished").utf8)
        try invalid.write(to: url)
        await #expect(throws: PortabilityError.malformedRecord(4)) {
            try await repo.stageImport(from: url, profile: fixture.profile, in: fixture.ledger)
        }
        #expect(try await repo.load(fixture.ledger).portability.sessions == [session])

        let text = "Day,Net,Memo\r\n2026-01-01,3,café 🧾"
        let bigEndian = try #require(text.data(using: .utf16BigEndian))
        try (Data([0xFE, 0xFF]) + bigEndian).write(to: url)
        let unicode = try DelimitedImport.normalize(url, profile: fixture.profile, currency: .usd)
        #expect(unicode.first?.memo == "café 🧾")
        try (Data([0xFE, 0xFF]) + bigEndian.dropLast()).write(to: url)
        #expect(throws: PortabilityError.invalidSource) {
            try DelimitedImport.normalize(url, profile: fixture.profile, currency: .usd)
        }

        let windows = Data("Day,Net,Memo\n2026-01-01,3,caf".utf8) + Data([0xE9])
        try windows.write(to: url)
        #expect(throws: PortabilityError.invalidSource) {
            try DelimitedImport.normalize(url, profile: fixture.profile, currency: .usd)
        }
        let profile = ImportProfile(name: "Windows", delimiter: .comma, dateColumn: "Day", amountColumn: "Net",
                                    memoColumn: "Memo", encoding: .windows1252, account: fixture.profile.account,
                                    inflowAccount: fixture.profile.inflowAccount, outflowAccount: fixture.profile.outflowAccount)
        #expect(try DelimitedImport.normalize(url, profile: profile, currency: .usd).first?.memo == "café")

        let file = try FileHandle(forWritingTo: url)
        defer { try? file.close() }
        try file.truncate(atOffset: UInt64(DelimitedImport.maximumBytes) + 1)
        #expect(throws: PortabilityError.sourceTooLarge) {
            try DelimitedImport.columns(in: url, delimiter: .comma, encoding: .unicode)
        }
    }

    @Test func importRollsBackAnEntireBatchAndResumesAcrossReopen() async throws {
        enum SaveFailure: Error { case simulated }
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store")
        let repo = try await SwiftDataLedgerRepository(url: url)
        let fixture = try await createLedger(in: repo)
        let data = Data("Day,Net,Memo\n2026-01-02,2,A\n2026-01-03,-1,B".utf8)
        let session = try await repo.stageImport(data, source: "cash.csv", profile: fixture.profile, in: fixture.ledger)
        let requested = Dictionary(uniqueKeysWithValues: session.rows.map { ($0.id, ImportDecision.post) })
        let failing = try await SwiftDataLedgerRepository(url: url, fault: { if $0 == .beforeSave { throw SaveFailure.simulated } })
        await #expect(throws: SaveFailure.simulated) {
            try await failing.applyImport(session.id, decisions: requested, in: fixture.ledger)
        }
        let reopened = try await SwiftDataLedgerRepository(url: url)
        #expect(try await reopened.load(fixture.ledger).portability.sessions == [session])
        #expect(try await reopened.auditTrail(for: fixture.ledger).isEmpty)
        _ = try await reopened.applyImport(session.id, decisions: requested, in: fixture.ledger)
        let posted = try await reopened.load(fixture.ledger)
        #expect(posted.snapshot.revision == 2)
        #expect(posted.snapshot.entries.map(\.id.rawValue) == session.rows.map(\.id))
        #expect(try await reopened.auditTrail(for: fixture.ledger).count == 2)
    }

    @Test func lateMatchRequiresFreshReviewAndLinksExistingPostingWithoutChangingBalance() async throws {
        let repo = try await workspaceRepository()
        let fixture = try await createLedger(in: repo)
        let source = Data("Day,Net,Memo\n2026-01-02,-2,Cafe".utf8)
        let first = try await repo.stageImport(source, source: "first.csv", profile: fixture.profile, in: fixture.ledger)
        let later = try await repo.stageImport(source, source: "later.csv", profile: fixture.profile, in: fixture.ledger)
        let firstRow = try #require(first.rows.first)
        let laterRow = try #require(later.rows.first)
        _ = try await repo.applyImport(first.id, decisions: [firstRow.id: .post], in: fixture.ledger)
        await #expect(throws: PortabilityError.staleReview) {
            try await repo.applyImport(later.id, decisions: [laterRow.id: .post], in: fixture.ledger)
        }
        let refreshed = try await repo.refreshImport(later.id, in: fixture.ledger)
        #expect(refreshed.rows.first?.matches == [firstRow.primaryPostingID])
        let patched = try await repo.applyImport(later.id, decisions: [laterRow.id: .link(firstRow.primaryPostingID)], in: fixture.ledger)
        let book = try await repo.load(fixture.ledger)
        #expect(book.snapshot.revision == 1)
        #expect(patched.decisions[laterRow.id] == .link(firstRow.primaryPostingID))
        #expect(book.portability.status(of: firstRow.primaryPostingID) == .cleared)
    }

    @Test func structuredJSONPreservesDraftsAndRejectsTamperedRestoreAndStalePreview() async throws {
        let repo = try await workspaceRepository()
        let fixture = try await createLedger(in: repo)
        let draft = JournalDraft(id: JournalDraftID(), ledgerID: fixture.ledger, memo: "Unposted evidence")
        try await repo.saveDraft(draft)
        let file = try await repo.nativeJSON(of: fixture.ledger)
        let output = try #require(String(data: file, encoding: .utf8))
        #expect(output.contains("Unposted evidence"))
        #expect(output.contains("\"chart\":{"))
        let tampered = Data(output.replacing("\"revision\":0", with: "\"revision\":99").utf8)
        await #expect(throws: LedgerRecoveryError.integrityFailed) {
            try await repo.prepareJSONRestore(tampered, recoveryPassword: "synthetic-test-passphrase", ledgerID: fixture.ledger)
        }
        let plan = try await repo.prepareJSONRestore(file, recoveryPassword: "synthetic-test-passphrase", ledgerID: fixture.ledger)
        let second = JournalDraft(id: JournalDraftID(), ledgerID: fixture.ledger)
        try await repo.saveDraft(second)
        await #expect(throws: LedgerRecoveryError.ledgerChanged) { try await repo.restore(plan) }
        #expect(Set(try await repo.drafts(for: fixture.ledger).map(\.id)) == [draft.id, second.id])
    }

    @Test func pdfHasReadablePagesForSelectedStatementPeriod() async throws {
        let repo = try await workspaceRepository()
        let fixture = try await createLedger(in: repo)
        let day = try AccountingDate(key: 20260102)
        let period = try AccountingPeriod(start: day, end: day)
        let report = try await LedgerReportExport(book: repo.load(fixture.ledger), period: period)
        let matched = try JSONDecoder().decode(LedgerReportExport.self, from: report.json())
        #expect(matched == report)
        #expect(String(decoding: report.csv(), as: UTF8.self).contains("2026-01-02,2026-01-02,0,\"Balance Sheet\",\"Assets\",,0.00,USD"))
        let bytes = try LedgerReportPDF.render(report)
        let provider = try #require(CGDataProvider(data: bytes as CFData))
        let document = try #require(CGPDFDocument(provider))
        #expect(document.numberOfPages >= 1)
        #expect(document.page(at: 1)?.getBoxRect(.mediaBox).width == 612)
        #expect(bytes.starts(with: "%PDF-".utf8))
    }

    @Test func prioritizedRulesPreserveRawTextAndSuggestMatchesAcrossYearBoundary() async throws {
        let repo = try await workspaceRepository()
        let fixture = try await createLedger(in: repo)
        let profile = ImportProfile(name: "Bank", delimiter: .comma, dateColumn: "Day", amountColumn: "Net",
            memoColumn: "Memo", account: fixture.profile.account, inflowAccount: fixture.profile.inflowAccount,
            outflowAccount: fixture.profile.outflowAccount,
            rules: [ImportRule(descriptionContains: "Cafe Downtown", merchant: "Downtown Coffee"),
                    ImportRule(descriptionContains: "Cafe", merchant: "Coffee")])
        let first = try await repo.stageImport(Data("Day,Net,Memo\n2025-12-31,-2,Café Downtown raw".utf8),
                                               source: "December.csv", profile: profile, in: fixture.ledger)
        let row = try #require(first.rows.first)
        #expect(row.memo == "Downtown Coffee")
        #expect(row.fields.last == "Café Downtown raw")
        _ = try await repo.applyImport(first.id, decisions: [row.id: .post], in: fixture.ledger)
        let next = try await repo.stageImport(Data("Day,Net,Memo\n2026-01-03,-2,Café".utf8),
                                              source: "January.csv", profile: profile, in: fixture.ledger)
        let candidate = try #require(next.rows.first)
        #expect(candidate.matches == [row.primaryPostingID])
        _ = try await repo.applyImport(next.id, decisions: [candidate.id: .link(row.primaryPostingID)], in: fixture.ledger)
        #expect(try await repo.load(fixture.ledger).snapshot.entries.count == 1)
        try await repo.checkIntegrity(of: fixture.ledger)
    }

    @Test func securityReconciliationKeepsMethodDifferenceAndLocksQuantityUntilReopened() async throws {
        let repo = try await workspaceRepository()
        let fixture = try await createLedger(in: repo)
        let account = LedgerAccount(id: AccountID(), ledgerID: fixture.ledger, classification: .init(type: .asset), role: .posting)
        try await repo.addAccount(account, named: "Broker investment", to: fixture.ledger)
        let security = InvestmentSecurity(symbol: "TEST", exchange: "NYSE", kind: .etf)
        let holding = InvestmentHolding(security: security, broker: "Fixture broker", account: account.id)
        try await repo.savePlan(.holding(holding), to: fixture.ledger)
        let day = try AccountingDate(key: 20260102)
        let cost = Money(minorUnits: 5000, currency: .usd)
        let zero = Money(minorUnits: 0, currency: .usd)
        let trade = WorkspaceActivity(date: day, event: .buy(holding.id, 2, cost, zero, fixture.profile.account))
        _ = try await repo.recordActivity(trade, in: fixture.ledger)
        let mismatch = SecurityReconciliation(holding: holding.id, date: day, quantity: 3, statementCost: cost)
        await #expect(throws: PortabilityError.unexplainedDifference) {
            try await repo.reconcileSecurity(mismatch, in: fixture.ledger)
        }
        let otherCost = Money(minorUnits: 5100, currency: .usd)
        let methodMissing = SecurityReconciliation(holding: holding.id, date: day, quantity: 2, statementCost: otherCost)
        await #expect(throws: PortabilityError.unexplainedDifference) {
            try await repo.reconcileSecurity(methodMissing, in: fixture.ledger)
        }
        let statement = SecurityReconciliation(holding: holding.id, date: day, quantity: 2, statementCost: otherCost,
                                               costExplanation: "Broker uses tax-lot cost.")
        try await repo.reconcileSecurity(statement, in: fixture.ledger)
        let split = WorkspaceActivity(date: day, event: .split(security.id, 2, 1))
        await #expect(throws: PortabilityError.lockedStatement) {
            try await repo.recordActivity(split, in: fixture.ledger)
        }
        let book = try await repo.load(fixture.ledger)
        #expect(book.portability.securityStatements.first?.bookCost == cost)
        #expect(book.snapshot.revision == 1)
        try await repo.reopenSecurityReconciliation(statement.id, in: fixture.ledger)
        _ = try await repo.recordActivity(split, in: fixture.ledger)
        try await repo.checkIntegrity(of: fixture.ledger)
        let reopened = try await repo.load(fixture.ledger)
        #expect(try reopened.planning.investments(through: day, currency: .usd).first?.quantity == 4)
        #expect(reopened.portability.securityStatements.first?.reopenedAt != nil)
    }

    private func compressedPropertyListPage(_ data: Data) throws -> Data {
        var compressed = Data(count: data.count)
        let count = compressed.withUnsafeMutableBytes { output in
            data.withUnsafeBytes { input in
                guard let target = output.bindMemory(to: UInt8.self).baseAddress,
                      let source = input.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_encode_buffer(target, output.count, source, input.count, nil, COMPRESSION_LZFSE)
            }
        }
        try #require(count > 0)
        var page = Data([0x44, 0x42, 0x50, 1])
        var size = UInt32(data.count).bigEndian
        withUnsafeBytes(of: &size) { page.append(contentsOf: $0) }
        page.append(compressed.prefix(count))
        return page
    }

    @Test func repeatedMatchSuggestionsStayCompactAcrossExportAndRestore() async throws {
        let repo = try await workspaceRepository()
        let fixture = try await createLedger(in: repo)
        let rows = (0..<2048).map { "2026-01-02,-2,Fixture \($0)" }.joined(separator: "\n")
        let source = Data(("Day,Net,Memo\n" + rows).utf8)
        let initial = try await repo.stageImport(source, source: "repeated.csv", profile: fixture.profile, in: fixture.ledger)
        let approved = Dictionary(uniqueKeysWithValues: initial.rows.prefix(50).map { ($0.id, ImportDecision.post) })
        _ = try await repo.applyImport(initial.id, decisions: approved, in: fixture.ledger)
        let reviewed = try await repo.refreshImport(initial.id, in: fixture.ledger)
        let pending = try #require(reviewed.rows.last)
        #expect(pending.matches.count == 50)
        #expect(pending.requiresReview)

        let password = "synthetic-test-passphrase"
        let encrypted = try await repo.encryptedBackup(of: fixture.ledger, password: password)
        let archive = try StorageCodec.decode(LedgerArchive.self, from: BackupEncryption.open(encrypted, password: password))
        #expect(String(decoding: archive.chart, as: UTF8.self).contains("\"rowPages\""))

        // Build the V1.0 uncompressed page layout from the same logical records.
        let decodedChart = try StorageCodec.decode(StoredChart.self, from: archive.chart)
        let inlineData = try JSONEncoder().encode(decodedChart)
        var legacyChart = try #require(JSONSerialization.jsonObject(with: inlineData) as? [String: Any])
        var legacyPortability = try #require(legacyChart["portability"] as? [String: Any])
        var legacySessions = try #require(legacyPortability["sessions"] as? [[String: Any]])
        let legacyRows = legacySessions[0].removeValue(forKey: "rows")
        let rowsJSON = try #require(legacyRows)
        let historicalRows = try JSONDecoder().decode([ImportRow].self, from: JSONSerialization.data(withJSONObject: rowsJSON))
        let pageEncoder = PropertyListEncoder()
        pageEncoder.outputFormat = .binary
        let historicalPages = try stride(from: 0, to: historicalRows.count, by: 500).map { start in
            try pageEncoder.encode(Array(historicalRows[start..<min(start + 500, historicalRows.count)]))
        }
        legacySessions[0]["rowPages"] = historicalPages.map { $0.base64EncodedString() }
        legacyPortability["sessions"] = legacySessions
        legacyChart["portability"] = legacyPortability
        let legacyStored = try StorageCodec.decode(StoredChart.self, from: JSONSerialization.data(withJSONObject: legacyChart))
        #expect(legacyStored.portability?.sessions == [reviewed])

        legacySessions[0]["rowPages"] = try historicalPages.map { try compressedPropertyListPage($0).base64EncodedString() }
        legacyPortability["sessions"] = legacySessions
        legacyChart["portability"] = legacyPortability
        let compressedLegacy = try StorageCodec.decode(StoredChart.self, from: JSONSerialization.data(withJSONObject: legacyChart))
        #expect(compressedLegacy.portability?.sessions == [reviewed])

        let encryptedTarget = try await workspaceRepository()
        let encryptedPlan = try await encryptedTarget.prepareRestore(encrypted, password: password, ledgerID: fixture.ledger)
        try await encryptedTarget.restore(encryptedPlan)
        #expect(try await encryptedTarget.load(fixture.ledger).portability.sessions.first == reviewed)

        let file = try await repo.nativeJSON(of: fixture.ledger)
        #expect(!String(decoding: file, as: UTF8.self).contains("\"rowPages\""))
        #expect(file.count < 2 * 1024 * 1024)

        let encoder = JSONEncoder()
        let current = try encoder.encode(reviewed)
        var legacy = try #require(JSONSerialization.jsonObject(with: current) as? [String: Any])
        legacy["matchGroups"] = nil
        legacy["rows"] = try JSONSerialization.jsonObject(with: encoder.encode(reviewed.rows))
        let oldFormat = try JSONSerialization.data(withJSONObject: legacy)
        #expect(try JSONDecoder().decode(ImportSession.self, from: oldFormat) == reviewed)

        let target = try await workspaceRepository()
        let plan = try await target.prepareJSONRestore(file, recoveryPassword: "synthetic-test-passphrase", ledgerID: fixture.ledger)
        try await target.restore(plan)
        #expect(try await target.load(fixture.ledger).portability.sessions.first == reviewed)
        let match = try #require(pending.matches.first)
        _ = try await target.applyImport(initial.id, decisions: [pending.id: .link(match)], in: fixture.ledger)
        #expect(try await target.load(fixture.ledger).snapshot.revision == 50)
    }

    private func workspaceRepository() async throws -> SwiftDataLedgerRepository {
        try await SwiftDataLedgerRepository(url: URL.temporaryDirectory.appending(path: "\(UUID()).store"))
    }

    private func createLedger(in repo: SwiftDataLedgerRepository) async throws -> (ledger: LedgerID, profile: ImportProfile) {
        let ledger = LedgerID()
        let bank = LedgerAccount(id: AccountID(), ledgerID: ledger, classification: .init(type: .asset), role: .posting, isCash: true)
        let counter = LedgerAccount(id: AccountID(), ledgerID: ledger, classification: .init(type: .expense), role: .posting)
        let chart = try ChartOfAccounts(ledgerID: ledger, accounts: [bank, counter])
        try await repo.create(chart: chart, baseCurrency: .usd)
        return (ledger, ImportProfile(name: "Fixture", delimiter: .comma, dateColumn: "Day", amountColumn: "Net",
            memoColumn: "Memo", account: bank.id, inflowAccount: counter.id, outflowAccount: counter.id))
    }
}
