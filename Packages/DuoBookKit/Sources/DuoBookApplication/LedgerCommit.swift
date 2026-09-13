import LedgerDomain

public struct LedgerCommit: Equatable, Sendable {
    public let revision: UInt64
    public let entries: [JournalEntry]

    package init(revision: UInt64, entries: [JournalEntry]) {
        self.revision = revision
        self.entries = entries
    }
}
