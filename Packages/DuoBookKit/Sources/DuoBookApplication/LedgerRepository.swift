import FinancialCore
import LedgerDomain

public protocol LedgerRepository: Sendable {
    func create(chart: ChartOfAccounts, baseCurrency: Currency) async throws
    func load(_ ledgerID: LedgerID) async throws -> LedgerBook
    func commit(_ command: LedgerCommand, to ledgerID: LedgerID) async throws -> LedgerCommit
    func saveDraft(_ draft: JournalDraft) async throws
    func drafts(for ledgerID: LedgerID) async throws -> [JournalDraft]
    func promote(_ draft: JournalDraft, as entry: JournalEntry) async throws -> LedgerCommit
    func auditTrail(for ledgerID: LedgerID) async throws -> [LedgerAuditEvent]
}
