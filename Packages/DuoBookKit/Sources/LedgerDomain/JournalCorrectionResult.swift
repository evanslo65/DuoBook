/// Committed correction entries and the revision they share.
public struct JournalCorrectionResult: Equatable, Sendable {
    public let reversal: JournalEntry
    public let replacement: JournalEntry?
    public let revision: UInt64
}
