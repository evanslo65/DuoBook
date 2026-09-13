import DuoBookApplication
import DuoBookPersistence
import FinancialCore
import FinancialReporting
import Foundation
import LedgerDomain
import Observation
import SwiftData

@MainActor
@Observable
final class LedgerWorkspaceModel {
    static let personalLedgerID = LedgerID(rawValue: UUID(uuid: (0xD0, 0xB0, 0x0C, 0x04, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1)))

    let ledgerID: LedgerID
    private let url: URL
    private var repository: SwiftDataLedgerRepository?
    private(set) var book: LedgerBook?
    private(set) var drafts: [JournalDraft] = []
    private(set) var isWriting = false

    init(url: URL, ledgerID: LedgerID = personalLedgerID) {
        self.url = url
        self.ledgerID = ledgerID
    }

    var accounts: [LedgerAccount] {
        (book?.chart.accountsInRollupOrder ?? []).sorted { left, right in
            let comparison = name(left.id).localizedStandardCompare(name(right.id))
            if comparison == .orderedSame { return left.id.rawValue.uuidString < right.id.rawValue.uuidString }
            return comparison == .orderedAscending
        }
    }

    var planning: WorkspacePlanning { book?.planning ?? WorkspacePlanning() }

    func savePlan(_ change: WorkspacePlanChange) async throws {
        try await write { repository in try await repository.savePlan(change, to: ledgerID) }
    }

    func recordActivity(_ activity: WorkspaceActivity) async throws {
        try await write { repository in _ = try await repository.recordActivity(activity, in: ledgerID) }
    }

    func confirm(_ template: UUID, date: AccountingDate, today: AccountingDate) async throws {
        try await write { repository in _ = try await repository.confirmOccurrence(template, date: date, asOf: today, in: ledgerID) }
    }

    var bookCurrencyAccounts: [LedgerAccount] { postingAccounts.filter { ($0.currency ?? currency) == currency } }

    var regularPostingAccounts: [LedgerAccount] {
        let dedicated = Set(planning.holdings.map(\.account) + planning.cards.map(\.account) + planning.loans.map(\.account))
        return bookCurrencyAccounts.filter { !dedicated.contains($0.id) }
    }

    var foreignCurrency: Currency? {
        switch currency {
        case .twd: .usd
        case .usd: .twd
        default: nil
        }
    }

    var postingAccounts: [LedgerAccount] { accounts.filter { $0.role == .posting } }
    var currency: Currency { book?.snapshot.baseCurrency ?? .usd }

    func name(_ id: AccountID) -> String {
        book?.accountNames[id] ?? id.rawValue.uuidString
    }

    func open() async throws {
        if repository == nil {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            repository = try await SwiftDataLedgerRepository(protectedURL: url)
        }
        do {
            try await refresh()
        } catch LedgerStorageError.ledgerNotFound(let missing) where missing == ledgerID {
            book = nil
            drafts = []
        }
    }

    func create(currency: Currency) async throws {
        let setup: [(LocalizedStringResource, LedgerDomain.AccountType, Bool)] = [
            ("Wallet", .asset, true), ("Checking", .asset, true), ("Opening equity", .equity, false),
            ("Salary", .income, false), ("Food", .expense, false), ("Other expenses", .expense, false)
        ]
        let accounts = setup.map { _, type, cash in
            LedgerAccount(id: AccountID(), ledgerID: ledgerID, classification: .init(type: type), role: .posting, isCash: cash)
        }
        let chart = try ChartOfAccounts(ledgerID: ledgerID, accounts: accounts)
        let names = Dictionary(uniqueKeysWithValues: zip(accounts.map(\.id), setup.map { String(localized: $0.0) }))
        try await write { repository in
            try await repository.create(chart: chart, baseCurrency: currency, accountNames: names)
        }
    }

    func addAccount(id: AccountID, name: String, type: LedgerDomain.AccountType, role: AccountRole, parent: AccountID?, cash: Bool,
                    currency: Currency? = nil) async throws {
        let account = LedgerAccount(id: id, ledgerID: ledgerID, classification: .init(type: type),
                                    role: role, parentID: parent, isCash: cash, currency: currency)
        try await write { repository in
            try await repository.addAccount(account, named: name, to: ledgerID)
        }
    }

    func save(_ draft: JournalDraft) async throws {
        try await write { repository in try await repository.saveDraft(draft) }
    }

    func guidedDraft(
        _ kind: GuidedEntryKind, id: JournalDraftID = JournalDraftID(), lineIDs: [PostingDraftID] = [PostingDraftID(), PostingDraftID()],
        date: AccountingDate, memo: String, from: AccountID, to: AccountID, amount: Money
    ) throws -> JournalDraft {
        let available = regularPostingAccounts
        guard lineIDs.count == 2,
              available.contains(where: { $0.id == from && kind.accepts($0, source: true) }),
              available.contains(where: { $0.id == to && kind.accepts($0, source: false) }), from != to else {
            throw WorkspaceError.invalidAccounts
        }
        return JournalDraft(id: id, ledgerID: ledgerID, effectiveDate: date, memo: memo.isEmpty ? kind.localizedName : memo, lines: [
            PostingDraft(id: lineIDs[0], accountID: to, side: .debit, originalAmount: amount, baseAmount: amount),
            PostingDraft(id: lineIDs[1], accountID: from, side: .credit, originalAmount: amount, baseAmount: amount)
        ])
    }

    func post(_ draft: JournalDraft, replacing saved: JournalDraft? = nil) async throws -> LedgerDomain.JournalEntry {
        let operation = OperationID(rawValue: draft.id.rawValue)
        let entry = try validatedEntry(draft, operation: operation)
        try await write { repository in
            if let saved {
                _ = try await repository.promote(draft, replacing: saved, as: entry)
            } else {
                _ = try await repository.commit(.post(entry), to: ledgerID)
            }
        }
        return entry
    }

    func correct(
        _ original: LedgerDomain.JournalEntry, entry draft: JournalDraft?, date: AccountingDate, identity: CorrectionIdentity
    ) async throws {
        guard date >= original.effectiveDate, draft?.effectiveDate.map({ $0 >= original.effectiveDate }) ?? true else {
            throw WorkspaceError.correctionDate
        }
        let replacement = try draft.map { try validatedEntry($0, operation: identity.operationID) }
        let correction = JournalCorrection(
            originalEntryID: original.id, reversalEntryID: identity.reversalID, operationID: identity.operationID,
            effectiveDate: date, reversalPostingIDs: identity.lineIDs, replacement: replacement
        )
        try await write { repository in _ = try await repository.commit(.correction(correction), to: ledgerID) }
    }

    func openCash(account: AccountID, equity: AccountID, date: AccountingDate, amount: Money, id: JournalEntryID) async throws {
        let opening = OpeningPositions(
            id: id, operationID: OperationID(rawValue: id.rawValue), effectiveDate: date,
            positions: [OpeningPosition(postingID: PostingID(rawValue: account.rawValue), accountID: account, amount: amount)],
            equityAccountID: equity, equityPostingID: PostingID(rawValue: equity.rawValue)
        )
        try await write { repository in _ = try await repository.commit(.opening(opening), to: ledgerID) }
    }

    var hasRecoveryCopy: Bool {
        guard let repository else { return false }
        return FileManager.default.fileExists(atPath: repository.recoveryURL.path)
    }

    var portability: LedgerPortability { book?.portability ?? LedgerPortability() }

    func stageImport(from url: URL, profile: ImportProfile) async throws -> UUID {
        var staged: UUID?
        try await write { repo in staged = try await repo.stageImport(from: url, profile: profile, in: ledgerID).id }
        guard let staged else { throw PortabilityError.invalidHistory }
        return staged
    }

    func reviewImport(_ id: UUID) async throws {
        try await write { repo in _ = try await repo.refreshImport(id, in: ledgerID) }
    }

    func applyImport(_ id: UUID, decisions: [UUID: ImportDecision]) async throws {
        try await write { repo in _ = try await repo.applyImport(id, decisions: decisions, in: ledgerID) }
    }

    func reverseImport(_ id: UUID, row: UUID, on date: AccountingDate) async throws {
        try await write { repo in try await repo.reverseImport(id, rows: [row], on: date, in: ledgerID) }
    }

    func reconcile(_ statement: StatementReconciliation) async throws {
        try await write { repo in try await repo.reconcile(statement, in: ledgerID) }
    }

    func reopenReconciliation(_ id: UUID) async throws {
        try await write { repo in try await repo.reopenReconciliation(id, in: ledgerID) }
    }

    func reconcileSecurity(_ statement: SecurityReconciliation) async throws {
        try await write { repo in try await repo.reconcileSecurity(statement, in: ledgerID) }
    }

    func reopenSecurity(_ id: UUID) async throws {
        try await write { repo in try await repo.reopenSecurityReconciliation(id, in: ledgerID) }
    }

    func json() async throws -> Data {
        try await openRepository().nativeJSON(of: ledgerID)
    }

    func preparePrototypeMigration(timeZone: TimeZone) async throws -> LedgerRestorePlan {
        let source = try PrototypeMigration.readOnlySource()
        let history = try PrototypeMigration.history(in: ModelContext(source), ledgerID: ledgerID, timeZone: timeZone)
        return try await openRepository().prepareInitialHistory(chart: history.chart, baseCurrency: .usd,
                                                                 names: history.names, entries: history.entries)
    }

    func prepareJSONRestore(_ data: Data, recoveryPassword: String) async throws -> LedgerRestorePlan {
        try await openRepository().prepareJSONRestore(data, recoveryPassword: recoveryPassword, ledgerID: ledgerID)
    }

    func reportExport(in period: AccountingPeriod, format: WorkspaceReportFormat) async throws -> Data {
        guard let book else { throw WorkspaceError.ledgerUnavailable }
        return try await Task.detached {
            if format == .pdf {
                let report = try LedgerReportExport(book: book, period: period) {
                    String(localized: String.LocalizationValue($0))
                }
                return try LedgerReportPDF.render(report, title: String(localized: "DuoBook Financial Statements")) { start, end, revision in
                    String(localized: "\(start) through \(end) · Journal revision \(revision)")
                }
            }
            let report = try LedgerReportExport(book: book, period: period)
            return try format == .csv ? report.csv() : report.json()
        }.value
    }

    func checkIntegrity() async throws {
        try await openRepository().checkIntegrity(of: ledgerID)
    }

    func csv() async throws -> Data {
        guard let book else { throw WorkspaceError.ledgerUnavailable }
        return await Task.detached { Data(LedgerCSV.postings(in: book).utf8) }.value
    }

    func backup(password: String) async throws -> Data {
        try await openRepository().encryptedBackup(of: ledgerID, password: password)
    }

    func recoveryCopy() async throws -> Data {
        try await LedgerFile.readBackup(from: openRepository().recoveryURL)
    }

    func prepareRestore(_ data: Data, password: String) async throws -> LedgerRestorePlan {
        try await openRepository().prepareRestore(data, password: password, ledgerID: ledgerID)
    }

    func restore(_ plan: LedgerRestorePlan) async throws {
        try await write { repository in try await repository.restore(plan) }
    }

    private func openRepository() throws -> SwiftDataLedgerRepository {
        guard let repository else { throw WorkspaceError.ledgerUnavailable }
        return repository
    }

    func commitFX(_ transaction: FXTransaction) async throws {
        try await write { repository in _ = try await repository.commit(.fx(transaction), to: ledgerID) }
    }

    func previewFXCorrection(_ correction: FXCorrection) async throws -> FXCorrectionPreview {
        try await openRepository().previewFXCorrection(correction, in: ledgerID)
    }

    func confirmFXCorrection(_ preview: FXCorrectionPreview) async throws {
        try await write { repository in _ = try await repository.confirmFXCorrection(preview) }
    }

    func saveQuote(_ quote: FXQuote) async throws {
        try await write { repository in try await repository.saveFXQuote(quote, to: ledgerID) }
    }

    func reports() throws -> LedgerReports {
        guard let book else { throw WorkspaceError.ledgerUnavailable }
        let presentation = ReportPresentation(creditCards: Set(book.planning.cards.map(\.account)))
        return try LedgerReports(snapshot: book.snapshot, chart: book.chart, presentation: presentation, fxQuotes: book.fxQuotes)
    }

    private func validatedEntry(_ draft: JournalDraft, operation: OperationID) throws -> LedgerDomain.JournalEntry {
        guard let book, let date = draft.effectiveDate else { throw WorkspaceError.incompleteEntry }
        let lines = try draft.lines.map { line in
            guard let account = line.accountID, let side = line.side, let original = line.originalAmount,
                  let base = line.baseAmount else { throw WorkspaceError.incompleteEntry }
            return try Posting(id: PostingID(rawValue: line.id.rawValue), ledgerID: draft.ledgerID, accountID: account,
                               side: side, originalAmount: original, baseAmount: base, ledgerCurrency: currency,
                               chart: book.chart, cashFlow: line.cashFlow)
        }
        let entry = try LedgerDomain.JournalEntry(
            id: JournalEntryID(rawValue: draft.id.rawValue), operationID: operation, ledgerID: draft.ledgerID,
            effectiveDate: date, baseCurrency: currency, memo: draft.memo, postings: lines, chart: book.chart
        )
        try reports().validateCashFlow(of: entry)
        return entry
    }

    private func write(_ action: (SwiftDataLedgerRepository) async throws -> Void) async throws {
        guard let repository else { throw WorkspaceError.ledgerUnavailable }
        guard !isWriting else { throw WorkspaceError.writeInProgress }
        isWriting = true
        defer { isWriting = false }
        try await action(repository)
        try await refresh()
    }

    private func refresh() async throws {
        guard let repository else { throw WorkspaceError.ledgerUnavailable }
        let loaded = try await repository.load(ledgerID)
        let saved = try await repository.drafts(for: ledgerID)
        book = loaded
        drafts = saved
    }
}
