import FinancialCore

public enum JournalCorrectionError: Error, Equatable, Sendable {
    case originalNotFound(JournalEntryID)
    case ineligibleOriginal(JournalEntryID)
    case alreadyReversed(JournalEntryID)
    case cyclicLink(JournalEntryID)
    case reversalBeforeOriginal(JournalEntryID)
    case reversalPostingCountMismatch(expected: Int, actual: Int)
    case ineligibleReplacement(JournalEntryID)
    case replacementOperationMismatch(expected: OperationID, actual: OperationID)
}
