import DuoBookApplication
import FinancialCore
import FinancialReporting
import Foundation
import LedgerDomain
import SwiftData

/// Local storage for an immutable journal. Writes serialize in this process.
@LedgerStorageActor
public final class SwiftDataLedgerRepository: LedgerRepository {
    enum SaveStage: Sendable {
        case beforeSave
        case afterSave
    }

    private struct State: Sendable {
        let chart: ChartOfAccounts
        let archive: LedgerArchive
        let storedChart: StoredChart
        let accountNames: [AccountID: String]
        let fxQuotes: [FXQuote]
        let planning: WorkspacePlanning
        let portability: LedgerPortability
        let currency: Currency
        let commands: [LedgerCommand]
        let promotions: [OperationID: JournalDraft]
        let audit: [LedgerAuditEvent]
    }

    private struct Rows {
        let book: StoredBook
        let operations: [StoredOperation]
        let audit: [StoredAudit]
        let drafts: [StoredDraftRecord]

        var archive: LedgerArchive {
            LedgerArchive(version: 1, ledgerID: LedgerID(rawValue: book.id), currency: book.currency, chart: book.chart,
                          revision: book.revision, operations: operations.map(LedgerArchive.Operation.init),
                          audit: audit.map(LedgerArchive.Audit.init), drafts: drafts.map(LedgerArchive.Draft.init))
        }

        func delete(from context: ModelContext) {
            operations.forEach { context.delete($0) }
            audit.forEach { context.delete($0) }
            drafts.forEach { context.delete($0) }
            context.delete(book)
        }
    }

    private var chartCache: (data: Data, chart: StoredChart)?
    private let container: ModelContainer
    private let protectedStoreURL: URL?
    public nonisolated let recoveryURL: URL
    private let clock: @Sendable () -> Date
    private let fault: @Sendable (SaveStage) throws -> Void

    public convenience init(url: URL, clock: @escaping @Sendable () -> Date = { Date() }) throws {
        try self.init(url: url, protectLocalFiles: false, clock: clock, fault: { _ in })
    }

    public convenience init(protectedURL: URL) throws {
        try self.init(url: protectedURL, protectLocalFiles: true, fault: { _ in })
    }

    init(url: URL, protectLocalFiles: Bool = false, clock: @escaping @Sendable () -> Date = { Date() },
         fault: @escaping @Sendable (SaveStage) throws -> Void) throws {
        if protectLocalFiles { try LedgerFileProtection.protectStore(at: url) }
        protectedStoreURL = protectLocalFiles ? url : nil
        recoveryURL = url.deletingLastPathComponent().appending(path: url.lastPathComponent + "-recovery", directoryHint: .isDirectory)
            .appending(path: "Before-Restore.duobook")
        let schema = Schema(versionedSchema: LedgerSchemaV2.self)
        container = try ModelContainer(for: schema, migrationPlan: LedgerMigrationPlan.self, configurations: [
            ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none),
        ])
        if protectLocalFiles { try LedgerFileProtection.protectStore(at: url) }
        self.clock = clock
        self.fault = fault
    }

    public func create(chart: ChartOfAccounts, baseCurrency: Currency) async throws {
        try await create(chart: chart, baseCurrency: baseCurrency, accountNames: [:])
    }

    public func create(chart: ChartOfAccounts, baseCurrency: Currency, accountNames: [AccountID: String]) async throws {
        try chart.validateForeignAccounts(base: baseCurrency)
        let ids = Set(chart.accountsInRollupOrder.map(\.id))
        let names = accountNames.mapValues { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard Set(names.keys).isSubset(of: ids), names.values.allSatisfy({ !$0.isEmpty }) else {
            throw LedgerStorageError.invalidAccountName
        }
        let context = try makeContext()
        guard try book(for: chart.ledgerID, in: context) == nil else {
            throw LedgerStorageError.ledgerAlreadyExists(chart.ledgerID)
        }
        let encodedChart = try StorageCodec.encode(StoredChart(chart, names: names))
        context.insert(StoredBook(id: chart.ledgerID.rawValue, currency: baseCurrency.rawValue, chart: encodedChart))
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    public func addAccount(_ account: LedgerAccount, named name: String, to ledgerID: LedgerID) async throws {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw LedgerStorageError.invalidAccountName }
        let context = try makeContext()
        guard let book = try book(for: ledgerID, in: context) else { throw LedgerStorageError.ledgerNotFound(ledgerID) }
        let stored = try StorageCodec.decode(StoredChart.self, from: book.chart)
        let chart = try stored.chart(for: ledgerID)
        var names = stored.names ?? [:]
        if chart.accountsInRollupOrder.contains(account), names[account.id] == name { return }
        let expanded = try ChartOfAccounts(ledgerID: ledgerID, accounts: Array(chart.accountsInRollupOrder.reversed()) + [account])
        guard let base = Currency(rawValue: book.currency) else { throw LedgerStorageError.inconsistentRecords(ledgerID) }
        try expanded.validateForeignAccounts(base: base)
        names[account.id] = name
        book.chart = try StorageCodec.encode(StoredChart(expanded, names: names, quotes: stored.quotes, planning: stored.planning, portability: stored.portability))
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    public func load(_ ledgerID: LedgerID) async throws -> LedgerBook {
        let state = try read(ledgerID)
        let ledger = try await replay(state)
        try await ledger.checkIntegrity()
        let snapshot = await ledger.snapshot()
        try state.planning.checkJournal(snapshot, chart: state.chart)
        try state.portability.checkJournal(snapshot, chart: state.chart)
        try state.portability.checkSecurities(state.planning, currency: state.currency)
        return LedgerBook(chart: state.chart, snapshot: snapshot, accountNames: state.accountNames,
                          fxQuotes: state.fxQuotes, planning: state.planning, portability: state.portability)
    }

    public func saveFXQuote(_ quote: FXQuote, to ledgerID: LedgerID) throws {
        let context = try makeContext()
        guard let book = try book(for: ledgerID, in: context),
              let base = Currency(rawValue: book.currency) else { throw LedgerStorageError.ledgerNotFound(ledgerID) }
        let stored = try StorageCodec.decode(StoredChart.self, from: book.chart)
        let row = StoredChart.Quote(quote)
        _ = try row.value(base: base)
        var quotes = stored.quotes ?? []
        if try quotes.last?.value(base: base) == quote { return }
        quotes.append(row)
        book.chart = try StorageCodec.encode(StoredChart(stored.chart(for: ledgerID), names: stored.names ?? [:], quotes: quotes, planning: stored.planning, portability: stored.portability))
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    public func auditTrail(for ledgerID: LedgerID) async throws -> [LedgerAuditEvent] {
        try read(ledgerID).audit
    }

    public func saveDraft(_ draft: JournalDraft) async throws {
        let context = try makeContext()
        guard try book(for: draft.ledgerID, in: context) != nil else {
            throw LedgerStorageError.ledgerNotFound(draft.ledgerID)
        }
        let payload = try StorageCodec.encode(StoredDraft(draft))
        if let record = try draftRecord(draft.id, in: draft.ledgerID, context: context) {
            record.payload = payload
        } else {
            context.insert(StoredDraftRecord(ledgerID: draft.ledgerID.rawValue, id: draft.id.rawValue, payload: payload))
        }
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    public func drafts(for ledgerID: LedgerID) async throws -> [JournalDraft] {
        let context = try makeContext()
        guard try book(for: ledgerID, in: context) != nil else { throw LedgerStorageError.ledgerNotFound(ledgerID) }
        let rawID = ledgerID.rawValue
        let records = try context.fetch(FetchDescriptor<StoredDraftRecord>(predicate: #Predicate { $0.ledgerID == rawID }))
        var ids: Set<JournalDraftID> = []
        return try records.sorted { $0.id.uuidString < $1.id.uuidString }.map { record in
            let draft = try StorageCodec.decode(StoredDraft.self, from: record.payload).draft
            guard draft.ledgerID == ledgerID, draft.id.rawValue == record.id, ids.insert(draft.id).inserted else {
                throw LedgerStorageError.inconsistentRecords(ledgerID)
            }
            return draft
        }
    }

    public func promote(_ draft: JournalDraft, as entry: JournalEntry) async throws -> LedgerCommit {
        try await promote(draft, replacing: draft, as: entry)
    }

    public func promote(_ draft: JournalDraft, replacing saved: JournalDraft, as entry: JournalEntry) async throws -> LedgerCommit {
        guard saved.id == draft.id, saved.ledgerID == draft.ledgerID, StoredDraft.matches(draft, entry: entry) else {
            throw LedgerStorageError.draftDoesNotMatchEntry(draft.id)
        }
        return try await commit(.post(entry), to: draft.ledgerID, promotion: (saved, draft))
    }

    public func commit(_ command: LedgerCommand, to ledgerID: LedgerID) async throws -> LedgerCommit {
        try await commit(command, to: ledgerID, promotion: nil)
    }

    public func previewFXCorrection(_ correction: FXCorrection, in ledgerID: LedgerID) async throws -> FXCorrectionPreview {
        let state = try read(ledgerID)
        let ledger = try await replay(state)
        let before = await ledger.snapshot()
        let edited = try await ledger.applyFXCorrection(correction)
        let after = await ledger.snapshot()
        let previous = Dictionary(uniqueKeysWithValues: before.entries.map { ($0.id, $0) })
        let recalculated = after.entries.compactMap { entry -> JournalEntryID? in
            guard let original = previous[entry.id], original != entry else { return nil }
            return entry.id
        }
        return FXCorrectionPreview(originalDate: edited.reversal.effectiveDate,
                                   replacementDate: edited.replacement?.effectiveDate, recalculatedEntries: recalculated,
                                   ledger: state.archive, correction: correction)
    }

    public func confirmFXCorrection(_ preview: FXCorrectionPreview) async throws -> LedgerCommit {
        try await commit(.fxCorrection(preview.correction), to: preview.ledger.ledgerID, promotion: nil, expected: preview.ledger)
    }

    private func commit(
        _ command: LedgerCommand, to ledgerID: LedgerID, promotion: (saved: JournalDraft, posted: JournalDraft)?,
        expected: LedgerArchive? = nil, planning: WorkspacePlanning? = nil
    ) async throws -> LedgerCommit {
        while true {
            let state = try read(ledgerID)
            if let expected, expected != state.archive, !state.commands.contains(command) {
                if planning != nil { throw PlanningError.stalePlan }
                throw FXError.staleReview
            }
            let ledger = try await replay(state)
            let result = try await command.apply(to: ledger)
            let snapshot = await ledger.snapshot()
            try (planning ?? state.planning).checkJournal(snapshot, chart: state.chart)
            try state.portability.checkJournal(snapshot, chart: state.chart)
            try state.portability.checkSecurities(planning ?? state.planning, currency: state.currency)
            // A restore can replace the journal at the same revision while replay is suspended.
            let context = try makeContext()
            guard let current = try rows(for: ledgerID, in: context, includeDrafts: false) else {
                throw LedgerStorageError.ledgerNotFound(ledgerID)
            }
            guard current.archive == state.archive else { continue }
            let book = current.book
            if state.commands.contains(where: { $0.operationID == command.operationID }) {
                guard state.promotions[command.operationID] == promotion?.posted else {
                    throw InMemoryLedgerError.operationConflict(command.operationID)
                }
                return result
            }
            guard let revision = Int64(exactly: result.revision) else { throw LedgerStorageError.revisionOverflow }

            var storedCommand = StoredCommand(command)
            var promotedRecord: StoredDraftRecord?
            if let promotion, case .post(let entry) = command {
                let saved = promotion.saved
                guard let record = try draftRecord(saved.id, in: ledgerID, context: context),
                      try StorageCodec.decode(StoredDraft.self, from: record.payload).draft == saved else {
                    throw LedgerStorageError.draftChanged(saved.id)
                }
                promotedRecord = record
                storedCommand = .promotion(StoredDraft(promotion.posted), StoredCommand.Entry(entry))
            }
            let row = StoredOperation(
                ledgerID: ledgerID.rawValue, id: command.operationID.rawValue, revision: revision,
                kind: command.kind.rawValue, payload: try StorageCodec.encode(storedCommand), recordedAt: clock()
            )
            do {
                context.insert(row)
                context.insert(StoredAudit(operation: row))
                if let planning {
                    book.chart = try encodePlanning(planning, into: book.chart, ledgerID: ledgerID)
                }
                book.revision = revision
                if let promotedRecord { context.delete(promotedRecord) }
                try fault(.beforeSave)
                try context.save()
            } catch {
                context.rollback()
                throw error
            }
            try fault(.afterSave)
            return result
        }
    }

    private func makeContext() throws -> ModelContext {
        if let protectedStoreURL { try LedgerFileProtection.protectStore(at: protectedStoreURL) }
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func book(for ledgerID: LedgerID, in context: ModelContext) throws -> StoredBook? {
        let id = ledgerID.rawValue
        let matches = try context.fetch(FetchDescriptor<StoredBook>(predicate: #Predicate { $0.id == id }))
        guard matches.count <= 1 else { throw LedgerStorageError.inconsistentRecords(ledgerID) }
        return matches.first
    }

    private func draftRecord(
        _ draftID: JournalDraftID, in ledgerID: LedgerID, context: ModelContext
    ) throws -> StoredDraftRecord? {
        let id = draftID.rawValue
        let ledger = ledgerID.rawValue
        let matches = try context.fetch(FetchDescriptor<StoredDraftRecord>(
            predicate: #Predicate { $0.ledgerID == ledger && $0.id == id }
        ))
        guard matches.count <= 1 else { throw LedgerStorageError.inconsistentRecords(ledgerID) }
        return matches.first
    }

    private func rows(for ledgerID: LedgerID, in context: ModelContext, includeDrafts: Bool = true) throws -> Rows? {
        guard let book = try book(for: ledgerID, in: context) else { return nil }
        let id = ledgerID.rawValue
        let operations = try context.fetch(FetchDescriptor<StoredOperation>(
            predicate: #Predicate { $0.ledgerID == id }, sortBy: [SortDescriptor(\.revision)]
        ))
        let audit = try context.fetch(FetchDescriptor<StoredAudit>(
            predicate: #Predicate { $0.ledgerID == id }, sortBy: [SortDescriptor(\.revision)]
        ))
        let drafts = includeDrafts ? try context.fetch(FetchDescriptor<StoredDraftRecord>(
            predicate: #Predicate { $0.ledgerID == id }
        )).sorted { $0.id.uuidString < $1.id.uuidString } : []
        return Rows(book: book, operations: operations, audit: audit, drafts: drafts)
    }

    private func read(_ ledgerID: LedgerID) throws -> State {
        let archive = try capture(ledgerID, includeDrafts: false)
        return try autoreleasepool { try decode(archive) }
    }

    private func decode(_ archive: LedgerArchive) throws -> State {
        let ledgerID = archive.ledgerID
        guard archive.version == 1 else { throw LedgerRecoveryError.unsupportedVersion }
        guard let currency = Currency(rawValue: archive.currency),
              archive.operations.count == archive.audit.count, Int64(archive.operations.count) == archive.revision else {
            throw LedgerStorageError.inconsistentRecords(ledgerID)
        }
        let storedChart: StoredChart
        if let cached = chartCache, cached.data == archive.chart {
            storedChart = cached.chart
        } else {
            chartCache = nil
            storedChart = try StorageCodec.decode(StoredChart.self, from: archive.chart)
            chartCache = (archive.chart, storedChart)
        }
        let chart = try storedChart.chart(for: ledgerID)
        try chart.validateForeignAccounts(base: currency)
        let fxQuotes = try (storedChart.quotes ?? []).map { try $0.value(base: currency) }
        let planning = storedChart.planning ?? WorkspacePlanning()
        try planning.validatePlans(chart: chart, currency: currency)
        let names = storedChart.names ?? [:]
        guard Set(names.keys).isSubset(of: Set(chart.accountsInRollupOrder.map(\.id))),
              names.values.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            throw LedgerStorageError.inconsistentRecords(ledgerID)
        }

        var commands: [LedgerCommand] = []
        var promotions: [OperationID: JournalDraft] = [:]
        var events: [LedgerAuditEvent] = []
        var operationIDs: Set<OperationID> = []
        for (index, pair) in zip(archive.operations, archive.audit).enumerated() {
            let (operation, event) = pair
            guard operation.payloadVersion == 1 else {
                throw LedgerStorageError.unsupportedPayloadVersion(operation.payloadVersion)
            }
            let payload = try StorageCodec.decode(StoredCommand.self, from: operation.payload)
            let command = try payload.command(chart: chart)
            let revision = UInt64(index) + 1
            guard operation.revision == Int64(revision), operation.id == command.operationID.rawValue,
                  operation.kind == command.kind.rawValue, operationIDs.insert(command.operationID).inserted,
                  event.revision == operation.revision, event.operationID == operation.id,
                  event.kind == operation.kind, event.recordedAt == operation.recordedAt,
                  event.recordedAt.timeIntervalSinceReferenceDate.isFinite else {
                throw LedgerStorageError.inconsistentRecords(ledgerID)
            }
            commands.append(command)
            promotions[command.operationID] = payload.promotedDraft
            events.append(LedgerAuditEvent(operationID: command.operationID, revision: revision,
                                          kind: command.kind, recordedAt: operation.recordedAt))
        }
        return State(
            chart: chart, archive: archive, storedChart: storedChart, accountNames: names, fxQuotes: fxQuotes, planning: planning,
            portability: storedChart.portability ?? LedgerPortability(),
            currency: currency, commands: commands, promotions: promotions, audit: events
        )
    }

    private func replay(_ state: State) async throws -> InMemoryLedger {
        let ledger = InMemoryLedger(chart: state.chart, baseCurrency: state.currency)
        for command in state.commands {
            _ = try await command.apply(to: ledger)
        }
        return ledger
    }
}

extension SwiftDataLedgerRepository {
    public nonisolated static var maximumBackupFileSize: Int { BackupEncryption.maximumFileSize }

    public func checkIntegrity(of ledgerID: LedgerID) async throws {
        let archive = try capture(ledgerID)
        _ = try await validate(archive)
    }

    public func encryptedBackup(of ledgerID: LedgerID, password: String) async throws -> Data {
        let archive = try capture(ledgerID)
        _ = try await validate(archive)
        return try await Task.detached {
            try BackupEncryption.seal(StorageCodec.encode(archive), password: password)
        }.value
    }

    public func prepareRestore(_ file: Data, password: String, ledgerID: LedgerID) async throws -> LedgerRestorePlan {
        let archive = try await Task.detached {
            let payload = try BackupEncryption.open(file, password: password)
            do {
                return try StorageCodec.decode(LedgerArchive.self, from: payload)
            } catch {
                throw LedgerRecoveryError.invalidFile
            }
        }.value
        return try await prepareRestoreArchive(archive, password: password, ledgerID: ledgerID)
    }

    public func nativeJSON(of ledgerID: LedgerID) async throws -> Data {
        let archive = try capture(ledgerID)
        let validated = try await validate(archive)
        return try await Task.detached {
            try autoreleasepool {
                try NativeLedgerExport(archive, chart: validated.chart).encode(maximumBytes: Self.maximumBackupFileSize)
            }
        }.value
    }

    public func prepareJSONRestore(_ file: Data, recoveryPassword: String, ledgerID: LedgerID) async throws -> LedgerRestorePlan {
        guard file.count <= Self.maximumBackupFileSize else { throw LedgerRecoveryError.fileTooLarge }
        let archive = try await Task.detached {
            let decoded: NativeLedgerExport
            do {
                decoded = try StorageCodec.decode(NativeLedgerExport.self, from: file)
            } catch {
                throw LedgerRecoveryError.invalidFile
            }
            return try decoded.archive()
        }.value
        return try await prepareRestoreArchive(archive, password: recoveryPassword, ledgerID: ledgerID)
    }

    private func prepareRestoreArchive(_ archive: LedgerArchive, password: String, ledgerID: LedgerID) async throws -> LedgerRestorePlan {
        guard archive.ledgerID == ledgerID else { throw LedgerRecoveryError.wrongLedger }
        let (snapshot, chart) = try await validate(archive)
        let previous = try rows(for: ledgerID, in: makeContext())?.archive
        let encryptedRecovery = try await Task.detached {
            try previous.map { try BackupEncryption.seal(StorageCodec.encode($0), password: password) }
        }.value
        return LedgerRestorePlan(currency: snapshot.baseCurrency, entryCount: snapshot.entries.count,
                                 accountCount: chart.accounts.count, draftCount: archive.drafts.count,
                                 importCount: chart.portability?.sessions.count ?? 0,
                                 reconciliationCount: (chart.portability?.reconciliations.count ?? 0) + (chart.portability?.securityStatements.count ?? 0),
                                 archive: archive, previous: previous,
                                 encryptedRecovery: encryptedRecovery)
    }

    /// Previews a historical ledger for an empty destination. Activation checks the destination again.
    public func prepareInitialHistory(chart: ChartOfAccounts, baseCurrency: Currency, names: [AccountID: String],
                                      entries: [(entry: JournalEntry, sourceDate: Date)]) async throws -> LedgerRestorePlan {
        let id = chart.ledgerID
        guard try book(for: id, in: makeContext()) == nil else { throw LedgerStorageError.ledgerAlreadyExists(id) }
        let operations = try entries.enumerated().map { index, item in
            let command = LedgerCommand.post(item.entry)
            return try LedgerArchive.Operation(id: command.operationID.rawValue, revision: Int64(index) + 1,
                                               kind: command.kind.rawValue, payload: StorageCodec.encode(StoredCommand(command)),
                                               payloadVersion: 1, recordedAt: item.sourceDate)
        }
        let archive = try LedgerArchive(version: 1, ledgerID: id, currency: baseCurrency.rawValue,
                                        chart: StorageCodec.encode(StoredChart(chart, names: names)),
                                        revision: Int64(operations.count), operations: operations,
                                        audit: operations.map(LedgerArchive.Audit.init), drafts: [])
        let (snapshot, _) = try await validate(archive)
        return LedgerRestorePlan(currency: baseCurrency, entryCount: snapshot.entries.count,
                                 accountCount: chart.accountsInRollupOrder.count, draftCount: 0,
                                 importCount: 0, reconciliationCount: 0, archive: archive, previous: nil,
                                 encryptedRecovery: nil)
    }

    public func restore(_ plan: LedgerRestorePlan) throws {
        let context = try makeContext()
        let ledgerID = plan.archive.ledgerID
        let previous = try rows(for: ledgerID, in: context)
        guard previous?.archive == plan.previous else { throw LedgerRecoveryError.ledgerChanged }
        if let recovery = plan.encryptedRecovery {
            try LedgerFileProtection.writeRecovery(recovery, to: recoveryURL)
        }

        let archive = plan.archive
        let id = ledgerID.rawValue
        do {
            previous?.delete(from: context)
            context.insert(StoredBook(id: id, currency: archive.currency, chart: archive.chart, revision: archive.revision))
            for row in archive.operations {
                context.insert(StoredOperation(ledgerID: id, id: row.id, revision: row.revision,
                                               kind: row.kind, payload: row.payload, recordedAt: row.recordedAt))
            }
            for row in archive.audit {
                context.insert(StoredAudit(ledgerID: id, operationID: row.operationID, revision: row.revision,
                                           kind: row.kind, recordedAt: row.recordedAt))
            }
            for row in archive.drafts {
                context.insert(StoredDraftRecord(ledgerID: id, id: row.id, payload: row.payload))
            }
            try fault(.beforeSave)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    private func capture(_ ledgerID: LedgerID, includeDrafts: Bool = true) throws -> LedgerArchive {
        try autoreleasepool {
            guard let rows = try rows(for: ledgerID, in: makeContext(), includeDrafts: includeDrafts) else {
                throw LedgerStorageError.ledgerNotFound(ledgerID)
            }
            return rows.archive
        }
    }

    private func validate(_ archive: LedgerArchive) async throws -> (snapshot: LedgerSnapshot, chart: StoredChart) {
        do {
            let state = try decode(archive)
            var draftIDs: Set<JournalDraftID> = []
            for row in archive.drafts {
                let draft = try StorageCodec.decode(StoredDraft.self, from: row.payload).draft
                guard draft.id.rawValue == row.id, draft.ledgerID == archive.ledgerID,
                      draftIDs.insert(draft.id).inserted, Set(draft.lines.map(\.id)).count == draft.lines.count else {
                    throw LedgerRecoveryError.integrityFailed
                }
            }

            let ledger = try await replay(state)
            try await ledger.checkIntegrity()
            let snapshot = await ledger.snapshot()
            try state.planning.checkJournal(snapshot, chart: state.chart)
            try state.portability.checkJournal(snapshot, chart: state.chart, checkImports: true)
            try state.portability.checkSecurities(state.planning, currency: state.currency)
            let totals = try BalanceAggregation(snapshot: snapshot, chart: state.chart)
            guard totals.revision == UInt64(archive.revision) else { throw LedgerRecoveryError.integrityFailed }
            if let first = snapshot.entries.map(\.effectiveDate).min(),
               let last = snapshot.entries.map(\.effectiveDate).max() {
                let reports = try LedgerReports(snapshot: snapshot, chart: state.chart)
                let period = try AccountingPeriod(start: first, end: last)
                _ = try reports.balanceSheet(through: last)
                _ = try reports.incomeStatement(in: period)
                _ = try reports.cashFlowStatement(in: period)
                _ = try reports.trialBalance(through: last)
            }
            return (snapshot, state.storedChart)
        } catch LedgerRecoveryError.unsupportedVersion {
            throw LedgerRecoveryError.unsupportedVersion
        } catch {
            throw LedgerRecoveryError.integrityFailed
        }
    }
}

extension SwiftDataLedgerRepository {
    public func savePlan(_ change: WorkspacePlanChange, to ledgerID: LedgerID) async throws {
        let state = try read(ledgerID)
        let ledger = try await replay(state)
        let snapshot = await ledger.snapshot()
        var planning = state.planning
        let today = try AccountingDate(instant: clock(), ledgerTimeZone: .gmt)
        try planning.update(change, chart: state.chart, snapshot: snapshot, asOf: today)
        try planning.checkJournal(snapshot, chart: state.chart)
        try state.portability.checkSecurities(planning, currency: state.currency)
        try storePlanning(planning, expected: state.archive)
    }

    public func recordActivity(_ activity: WorkspaceActivity, in ledgerID: LedgerID) async throws -> LedgerCommit {
        if case .occurrence = activity.event { throw PlanningError.invalidOccurrence }
        guard activity.date <= (try AccountingDate(instant: clock(), ledgerTimeZone: .gmt)) else {
            throw PlanningError.futureOccurrence
        }
        return try await saveActivity(activity, state: read(ledgerID))
    }

    public func confirmOccurrence(_ template: UUID, date: AccountingDate, asOf: AccountingDate,
                                  in ledgerID: LedgerID) async throws -> LedgerCommit {
        guard date <= asOf, date <= (try AccountingDate(instant: clock(), ledgerTimeZone: .gmt)) else {
            throw PlanningError.futureOccurrence
        }
        let state = try read(ledgerID)
        if let previous = state.planning.activities.first(where: { activity in
            if case .occurrence(let id, _, _, _) = activity.event { return id == template && activity.date == date }
            return false
        }) {
            return try await saveActivity(previous, state: state)
        }
        guard let rule = state.planning.recurring.first(where: { $0.id == template }),
              try rule.occurrences(from: date, through: date) == [date] else { throw PlanningError.invalidOccurrence }
        let activity = WorkspaceActivity(date: date, event: .occurrence(template, rule.debit, rule.credit, rule.amount), memo: rule.name)
        return try await saveActivity(activity, state: state)
    }

    private func saveActivity(_ activity: WorkspaceActivity, state: State) async throws -> LedgerCommit {
        var planning = state.planning
        let ledgerID = state.archive.ledgerID
        if let old = planning.activities.first(where: { $0.id == activity.id }) {
            guard old == activity else { throw InMemoryLedgerError.operationConflict(activity.operationID) }
        } else {
            planning.append(activity)
        }
        let entries = try planning.journalEntries(chart: state.chart, currency: state.currency)
        if let entry = entries[activity.id] {
            return try await commit(.post(entry), to: ledgerID, promotion: nil, expected: state.archive, planning: planning)
        }
        let snapshot = try await replay(state).snapshot()
        try planning.checkJournal(snapshot, chart: state.chart)
        try state.portability.checkSecurities(planning, currency: state.currency)
        try storePlanning(planning, expected: state.archive)
        return LedgerCommit(revision: snapshot.revision, entries: [])
    }

    private func encodePlanning(_ planning: WorkspacePlanning, into data: Data, ledgerID: LedgerID) throws -> Data {
        let stored = try StorageCodec.decode(StoredChart.self, from: data)
        return try StorageCodec.encode(StoredChart(stored.chart(for: ledgerID), names: stored.names ?? [:],
                                                   quotes: stored.quotes, planning: planning, portability: stored.portability))
    }

    private func storePlanning(_ planning: WorkspacePlanning, expected: LedgerArchive) throws {
        let context = try makeContext()
        guard let current = try rows(for: expected.ledgerID, in: context, includeDrafts: false),
              current.archive == expected else { throw PlanningError.stalePlan }
        let old = try StorageCodec.decode(StoredChart.self, from: current.book.chart).planning ?? WorkspacePlanning()
        guard old != planning else { return }
        current.book.chart = try encodePlanning(planning, into: current.book.chart, ledgerID: expected.ledgerID)
        do {
            try fault(.beforeSave)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}

extension SwiftDataLedgerRepository {
    public nonisolated static let maximumImportBatch = 500

    public func stageImport(_ data: Data, source: String, profile: ImportProfile, in ledgerID: LedgerID) async throws -> ImportSession {
        try await stageImport(source: source, profile: profile, in: ledgerID) { currency in
            try DelimitedImport.normalize(data, profile: profile, currency: currency)
        }
    }

    public func stageImport(from url: URL, profile: ImportProfile, in ledgerID: LedgerID) async throws -> ImportSession {
        try await stageImport(source: url.lastPathComponent, profile: profile, in: ledgerID) { currency in
            try DelimitedImport.normalize(url, profile: profile, currency: currency)
        }
    }

    private func stageImport(source: String, profile: ImportProfile, in ledgerID: LedgerID,
                             normalize: @escaping @Sendable (Currency) throws -> [ImportRow]) async throws -> ImportSession {
        let state = try read(ledgerID)
        try profile.validate(chart: state.chart, currency: state.currency)
        let currency = state.currency
        var rows = try await Task.detached { try normalize(currency) }.value
        let snapshot = try await replay(state).snapshot()
        let reports = try LedgerReports(snapshot: snapshot, chart: state.chart)
        let dedicated = Set(state.planning.holdings.map(\.account) + state.planning.cards.map(\.account) + state.planning.loans.map(\.account))
        for start in stride(from: 0, to: rows.count, by: ImportSession.pageSize) {
            autoreleasepool {
                for index in start..<min(start + ImportSession.pageSize, rows.count) {
                    guard rows[index].error == nil else { continue }
                    do {
                        let entry = try rows[index].entry(profile: profile, chart: state.chart)
                        if entry.postings.contains(where: { dedicated.contains($0.accountID) }) {
                            rows[index].postingError = "Link an existing posting from the Planning workflow."
                        } else {
                            try reports.validateCashFlow(of: entry)
                        }
                    } catch {
                        rows[index].postingError = "Check the mapped counter account and cash flow category."
                    }
                }
            }
        }
        var session = ImportSession(source: source, profile: profile, stagedAt: clock(), rows: consume rows)
        try session.updateMatches(snapshot: snapshot, chart: state.chart, history: state.portability.sessions)
        try session.prepareStoragePages()
        var portability = state.portability
        if let index = portability.profiles.firstIndex(where: { $0.id == profile.id }) {
            portability.profiles[index] = profile
        } else {
            portability.profiles.append(profile)
        }
        portability.sessions.append(session)
        try savePortability(portability, expected: state)
        return session
    }

    public func refreshImport(_ id: UUID, in ledgerID: LedgerID) async throws -> ImportSession {
        let state = try read(ledgerID)
        var portability = state.portability
        guard let index = portability.sessions.firstIndex(where: { $0.id == id }) else {
            throw PortabilityError.invalidDecision
        }
        let snapshot = try await replay(state).snapshot()
        try portability.sessions[index].updateMatches(snapshot: snapshot, chart: state.chart, history: state.portability.sessions)
        try portability.sessions[index].prepareStoragePages()
        try savePortability(portability, expected: state)
        return portability.sessions[index]
    }

    public func applyImport(_ id: UUID, decisions: [UUID: ImportDecision], in ledgerID: LedgerID) async throws -> ImportSession {
        let state = try read(ledgerID)
        var portability = state.portability
        guard !decisions.isEmpty, decisions.count <= Self.maximumImportBatch,
              let index = portability.sessions.firstIndex(where: { $0.id == id }) else { throw PortabilityError.invalidDecision }
        var session = portability.sessions[index]
        let requested = decisions.filter { session.decisions[$0.key] != $0.value }
        guard !requested.isEmpty else { return session }
        guard requested.keys.allSatisfy({ session.decisions[$0] == nil }) else { throw PortabilityError.invalidDecision }
        let ledger = try await replay(state)
        let prior = await ledger.snapshot()
        let reviewed = session
        try session.updateMatches(snapshot: prior, chart: state.chart, history: portability.sessions)
        let chosen = session.rows.indices.filter { requested[session.rows[$0].id] != nil }
        guard chosen.count == requested.count else { throw PortabilityError.invalidDecision }
        var operations: [(LedgerCommand, Int64)] = []
        let reports = try LedgerReports(snapshot: prior, chart: state.chart)
        let reviewedAt = clock()
        var decisionDates = session.decisionDates ?? [:]
        for index in chosen {
            let row = session.rows[index]
            guard row.error == nil, let decision = requested[row.id] else { throw PortabilityError.invalidDecision }
            guard row == reviewed.rows[index] else { throw PortabilityError.staleReview }
            switch decision {
            case .post:
                guard row.postingError == nil else { throw PortabilityError.invalidDecision }
                let entry = try row.entry(profile: session.profile, chart: state.chart)
                try reports.validateCashFlow(of: entry)
                let command = LedgerCommand.post(entry)
                let commit = try await command.apply(to: ledger)
                guard let revision = Int64(exactly: commit.revision) else { throw LedgerStorageError.revisionOverflow }
                operations.append((command, revision))
            case .link(let posting):
                guard row.matches.contains(posting) else { throw PortabilityError.invalidDecision }
            case .exclude:
                guard row.requiresReview else { throw PortabilityError.invalidDecision }
            }
            session.decisions[row.id] = decision
            decisionDates[row.id] = reviewedAt
        }
        session.decisionDates = decisionDates
        try session.prepareStoragePages()
        portability.sessions[index] = session
        let snapshot = await ledger.snapshot()
        try state.planning.checkJournal(snapshot, chart: state.chart)
        try portability.checkJournal(snapshot, chart: state.chart, checkImports: true)
        try savePortability(portability, expected: state, operations: operations)
        return session
    }

    public func reverseImport(_ id: UUID, rows: Set<UUID>, on date: AccountingDate, in ledgerID: LedgerID) async throws {
        let state = try read(ledgerID)
        var portability = state.portability
        guard !rows.isEmpty, rows.count <= Self.maximumImportBatch,
              let index = portability.sessions.firstIndex(where: { $0.id == id }) else { throw PortabilityError.invalidDecision }
        var session = portability.sessions[index]
        let ledger = try await replay(state)
        let before = await ledger.snapshot()
        let entries = Dictionary(uniqueKeysWithValues: before.entries.map { ($0.id, $0) })
        var reversals = session.reversals
        var operations: [(LedgerCommand, Int64)] = []
        for row in rows.sorted(by: { $0.uuidString < $1.uuidString }) {
            guard session.decisions[row] == .post, let original = entries[JournalEntryID(rawValue: row)],
                  date >= original.effectiveDate else { throw PortabilityError.invalidDecision }
            if let reversal = reversals[row] {
                guard entries[reversal]?.effectiveDate == date else { throw PortabilityError.invalidDecision }
                continue
            }
            let reversal = JournalEntryID()
            let command = LedgerCommand.correction(JournalCorrection(
                originalEntryID: original.id, reversalEntryID: reversal, operationID: OperationID(), effectiveDate: date,
                reversalPostingIDs: original.postings.map { _ in PostingID() }
            ))
            let commit = try await command.apply(to: ledger)
            guard let revision = Int64(exactly: commit.revision) else { throw LedgerStorageError.revisionOverflow }
            operations.append((command, revision))
            reversals[row] = reversal
        }
        guard !operations.isEmpty else { return }
        session.reversalIDs = reversals
        portability.sessions[index] = session
        let snapshot = await ledger.snapshot()
        try state.planning.checkJournal(snapshot, chart: state.chart)
        try portability.checkJournal(snapshot, chart: state.chart, checkImports: true)
        try savePortability(portability, expected: state, operations: operations)
    }

    public func reconcile(_ statement: StatementReconciliation, in ledgerID: LedgerID) async throws {
        let state = try read(ledgerID)
        var portability = state.portability
        if let existing = portability.reconciliations.first(where: { $0.id == statement.id }) {
            guard existing.sameRequest(as: statement), existing.reopenedAt == nil else { throw PortabilityError.invalidHistory }
            return
        }
        let snapshot = try await replay(state).snapshot()
        var recorded = statement
        try recorded.complete(in: snapshot, at: clock())
        portability.reconciliations.append(recorded)
        try portability.checkJournal(snapshot, chart: state.chart)
        try savePortability(portability, expected: state)
    }

    public func reopenReconciliation(_ id: UUID, in ledgerID: LedgerID) throws {
        let state = try read(ledgerID)
        var portability = state.portability
        guard let index = portability.reconciliations.firstIndex(where: { $0.id == id }) else { throw PortabilityError.invalidHistory }
        guard portability.reconciliations[index].reopenedAt == nil else { return }
        portability.reconciliations[index].reopenedAt = clock()
        try savePortability(portability, expected: state)
    }

    public func reconcileSecurity(_ statement: SecurityReconciliation, in ledgerID: LedgerID) throws {
        let state = try read(ledgerID)
        var portability = state.portability
        guard statement.reopenedAt == nil, statement.bookCost == nil,
              let position = try state.planning.investments(through: statement.date, currency: state.currency)
                  .first(where: { $0.id == statement.holding }) else { throw PortabilityError.invalidHistory }
        _ = try statement.compare(to: position)
        var recorded = statement
        recorded.bookCost = position.basis
        if let existing = portability.securityStatements.first(where: { $0.id == recorded.id }) {
            guard existing == recorded else { throw PortabilityError.invalidHistory }
            return
        }
        portability.storedSecurityStatements = portability.securityStatements + [recorded]
        try portability.checkSecurities(state.planning, currency: state.currency)
        try savePortability(portability, expected: state)
    }

    public func reopenSecurityReconciliation(_ id: UUID, in ledgerID: LedgerID) throws {
        let state = try read(ledgerID)
        var portability = state.portability
        var statements = portability.securityStatements
        guard let index = statements.firstIndex(where: { $0.id == id }) else { throw PortabilityError.invalidHistory }
        guard statements[index].reopenedAt == nil else { return }
        statements[index].reopenedAt = clock()
        portability.storedSecurityStatements = statements
        try savePortability(portability, expected: state)
    }

    private func savePortability(_ value: LedgerPortability, expected: State,
                                 operations: [(LedgerCommand, Int64)] = []) throws {
        try autoreleasepool {
            let context = try makeContext()
            guard let current = try rows(for: expected.archive.ledgerID, in: context, includeDrafts: false),
                  current.archive == expected.archive else { throw PortabilityError.staleReview }
            var chart = expected.storedChart
            chart.portability = value
            let data = try StorageCodec.encode(chart)
            do {
                current.book.chart = data
                for (command, revision) in operations {
                    let row = StoredOperation(ledgerID: expected.archive.ledgerID.rawValue, id: command.operationID.rawValue,
                                              revision: revision, kind: command.kind.rawValue,
                                              payload: try StorageCodec.encode(StoredCommand(command)), recordedAt: clock())
                    context.insert(row)
                    context.insert(StoredAudit(operation: row))
                    current.book.revision = revision
                }
                try fault(.beforeSave)
                try context.save()
            } catch {
                context.rollback()
                throw error
            }
            chartCache = (data, chart)
            try fault(.afterSave)
        }
    }
}
