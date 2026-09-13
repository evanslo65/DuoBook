#if os(macOS)
import Darwin
import DuoBookApplication
import DuoBookPersistence
import FinancialCore
import FinancialReporting
import Foundation
import LedgerDomain
import Testing

@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["DUOBOOK_RELEASE_BENCHMARKS"] == "1"))
struct ReleaseCandidateBenchmarks {
    @Test(arguments: [1_000, 25_000, 100_000, 500_000])
    func statementsAtReleaseScale(_ count: Int) async throws {
        let ledgerID = LedgerID(rawValue: makeUUID(1, namespace: 1))
        let currency = Currency.usd
        let cashID = AccountID(rawValue: makeUUID(2, namespace: 1))
        let accountCount = [1_000: 20, 25_000: 50, 100_000: 150][count] ?? 300
        let incomeIDs = (3...(accountCount + 1)).map { AccountID(rawValue: makeUUID($0, namespace: 1)) }
        let chart = try ChartOfAccounts(ledgerID: ledgerID, accounts: [
            LedgerAccount(id: cashID, ledgerID: ledgerID, classification: .init(type: .asset), role: .posting, isCash: true)
        ] + incomeIDs.map { LedgerAccount(id: $0, ledgerID: ledgerID, classification: .init(type: .income), role: .posting) })
        let ledger = InMemoryLedger(chart: chart, baseCurrency: currency)
        let start = try AccountingDate(key: 19950101)
        var days = [start]
        for _ in 1..<10_950 {
            if let last = days.last { days.append(try last.successor()) }
        }
        let end = try #require(days.last)
        let total = Money(minorUnits: Int64(count) * 100, currency: currency)
        let clock = ContinuousClock()
        let seedTime = try await clock.measure {
            for n in 0..<count {
                let income = incomeIDs[n % incomeIDs.count]
                let additional = incomeIDs[(n + 1) % incomeIDs.count]
                let lineCount = n.isMultiple(of: 2) ? 2 : 3
                func posting(_ account: AccountID, _ side: PostingSide, _ units: Int64, _ line: Int) throws -> Posting {
                    let money = Money(minorUnits: units, currency: currency)
                    return try Posting(id: PostingID(rawValue: makeUUID(n * 3 + line, namespace: 4)),
                                       ledgerID: ledgerID, accountID: account, side: side, originalAmount: money,
                                       baseAmount: money, ledgerCurrency: currency, chart: chart)
                }
                var lines = try [posting(cashID, .debit, 100, 0), posting(income, .credit, lineCount == 2 ? 100 : 60, 1)]
                if lineCount == 3 { lines.append(try posting(additional, .credit, 40, 2)) }
                let entry = try JournalEntry(id: JournalEntryID(rawValue: makeUUID(n, namespace: 2)),
                                             operationID: OperationID(rawValue: makeUUID(n, namespace: 3)), ledgerID: ledgerID,
                                             effectiveDate: days[n % days.count], baseCurrency: currency,
                                             postings: lines, chart: chart)
                _ = try await ledger.apply(entry)
            }
        }
        let snapshot = await ledger.snapshot()
        let period = try AccountingPeriod(start: start, end: end)

        func verify() throws {
            let reports = try LedgerReports(snapshot: snapshot, chart: chart)
            let trial = try reports.trialBalance(through: end)
            let income = try reports.incomeStatement(in: period)
            let cash = try reports.cashFlowStatement(in: period)
            let balance = try reports.balanceSheet(through: end)
            #expect(trial.totalDebits == total)
            #expect(trial.totalCredits == total)
            #expect(income.netIncome == total)
            #expect(cash.endingCash == total)
            #expect(balance.assets == total)
            #expect(balance.equity == total)
        }

        let first = try clock.measure { try verify() }
        let repeatCalculation = try clock.measure { try verify() }
        print("RC statements entries=\(count) postings=\(count * 5 / 2) accounts=\(accountCount) seed=\(seedTime) first=\(first) repeat=\(repeatCalculation)")
    }

    @Test func stageOneHundredThousandStatementRows() async throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = root.appending(path: "Benchmark.store")
        let ledgerID = LedgerID(rawValue: makeUUID(1, namespace: 5))
        let bank = LedgerAccount(id: AccountID(rawValue: makeUUID(2, namespace: 5)), ledgerID: ledgerID,
                                 classification: .init(type: .asset), role: .posting, isCash: true)
        let income = LedgerAccount(id: AccountID(rawValue: makeUUID(3, namespace: 5)), ledgerID: ledgerID,
                                   classification: .init(type: .income), role: .posting)
        let chart = try ChartOfAccounts(ledgerID: ledgerID, accounts: [bank, income])
        let profile = ImportProfile(name: "Benchmark", delimiter: .comma, dateColumn: "Date", amountColumn: "Amount",
                                    memoColumn: "Memo", identityColumn: "Ref", account: bank.id,
                                    inflowAccount: income.id, outflowAccount: income.id)
        let source = root.appending(path: "benchmark.csv")
        try writeStatement(to: source)
        let sourceBytes = try #require(source.resourceValues(forKeys: [.fileSizeKey]).fileSize)
        try await importAndExport(source: source, store: store, chart: chart, profile: profile, sourceBytes: sourceBytes)

        let reopenTime = try await ContinuousClock().measure {
            let reopened = try await SwiftDataLedgerRepository(url: store)
            let book = try await reopened.load(ledgerID)
            #expect(book.snapshot.revision == 500)
            #expect(book.snapshot.debitPositiveBalances[bank.id] == Money(minorUnits: 50_000, currency: .usd))
            #expect(book.portability.sessions.first?.rows.count == 100_000)
        }
        let reopenPeak = peakResidentBytes()
        print("RC import reopen=\(reopenTime) process peak RSS bytes=\(reopenPeak)")
        if ProcessInfo.processInfo.environment["DUOBOOK_IMPORT_MEMORY_GATE"] == "1" {
            #expect(reopenPeak > 0 && reopenPeak < 250_000_000)
        }
    }

    private func importAndExport(source: URL, store: URL, chart: ChartOfAccounts,
                                 profile: ImportProfile, sourceBytes: Int) async throws {
        let ledgerID = chart.ledgerID
        let repo = try await SwiftDataLedgerRepository(url: store)
        try await repo.create(chart: chart, baseCurrency: .usd)
        let clock = ContinuousClock()
        let start = clock.now
        let (sessionID, selected) = try await stage(source: source, repo: repo, profile: profile, ledgerID: ledgerID)
        let stagedAt = clock.now
        let stagePeak = peakResidentBytes()
        #expect(try await repo.applyImport(sessionID, decisions: selected, in: ledgerID).decisions.count == 500)
        let appliedAt = clock.now
        let appliedPeak = peakResidentBytes()
        #expect(try await repo.refreshImport(sessionID, in: ledgerID).rows.last?.matches.count == 50)
        let refreshedAt = clock.now
        let refreshPeak = peakResidentBytes()
        let exportBytes = try await repo.nativeJSON(of: ledgerID).count
        let exportedAt = clock.now
        #expect(exportBytes > 0 && exportBytes < SwiftDataLedgerRepository.maximumBackupFileSize)
        print("RC import rows=100000 bytes=\(sourceBytes) stage=\(start.duration(to: stagedAt)) apply500=\(stagedAt.duration(to: appliedAt)) refresh=\(appliedAt.duration(to: refreshedAt)) jsonBytes=\(exportBytes) export=\(refreshedAt.duration(to: exportedAt))")
        print("RC import process peak RSS bytes through stage=\(stagePeak) apply500=\(appliedPeak) refresh=\(refreshPeak) export=\(peakResidentBytes())")
    }

    private func stage(source: URL, repo: SwiftDataLedgerRepository, profile: ImportProfile,
                       ledgerID: LedgerID) async throws -> (UUID, [UUID: ImportDecision]) {
        #expect(try DelimitedImport.columns(in: source, delimiter: .comma, encoding: .unicode) == ["Date", "Amount", "Memo", "Ref"])
        let session = try await repo.stageImport(from: source, profile: profile, in: ledgerID)
        #expect(session.rows.count == 100_000)
        #expect(session.rows.allSatisfy { $0.error == nil && $0.requiresReview })
        let selected = Dictionary(uniqueKeysWithValues: session.rows.prefix(500).map { ($0.id, ImportDecision.post) })
        return (session.id, selected)
    }

    private func writeStatement(to url: URL) throws {
        try Data("Date,Amount,Memo,Ref\n".utf8).write(to: url)
        let file = try FileHandle(forWritingTo: url)
        defer { try? file.close() }
        try file.seekToEnd()
        for start in stride(from: 0, to: 100_000, by: 500) {
            var batch = Data()
            for row in start..<(start + 500) {
                batch.append(contentsOf: "2026-01-01,1.00,Synthetic deposit,\(row)\n".utf8)
            }
            try file.write(contentsOf: batch)
        }
    }

    private func peakResidentBytes() -> Int {
        var usage = rusage()
        return getrusage(RUSAGE_SELF, &usage) == 0 ? usage.ru_maxrss : 0
    }

    private func makeUUID(_ value: Int, namespace: UInt8) -> UUID {
        let bits = UInt32(value)
        return UUID(uuid: (namespace, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
                           UInt8(truncatingIfNeeded: bits >> 24), UInt8(truncatingIfNeeded: bits >> 16),
                           UInt8(truncatingIfNeeded: bits >> 8), UInt8(truncatingIfNeeded: bits)))
    }
}
#endif
