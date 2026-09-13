import FinancialCore

public enum JournalEntryKind: Hashable, Sendable {
    case activity
    case opening
    case reversal(of: JournalEntryID)
    case replacement(of: JournalEntryID)
}
