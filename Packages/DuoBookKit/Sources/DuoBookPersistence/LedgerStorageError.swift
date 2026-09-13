import FinancialCore

public enum LedgerStorageError: Error, Equatable, Sendable {
    case ledgerAlreadyExists(LedgerID)
    case ledgerNotFound(LedgerID)
    case inconsistentRecords(LedgerID)
    case unsupportedPayloadVersion(Int)
    case invalidPayload
    case draftChanged(JournalDraftID)
    case draftDoesNotMatchEntry(JournalDraftID)
    case revisionOverflow
    case invalidAccountName
}
