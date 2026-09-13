/// The entry and revision recorded by its first successful application.
public struct LedgerApplicationResult: Equatable, Sendable {
    public let entry: JournalEntry
    public let revision: UInt64
}
