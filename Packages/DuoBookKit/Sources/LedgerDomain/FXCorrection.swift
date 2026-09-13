import FinancialCore

/// Reverses a foreign event on its original day and optionally substitutes revised instructions.
public struct FXCorrection: Codable, Equatable, Sendable {
    public let original: JournalEntryID
    public let operationID: OperationID
    public let reversalID: JournalEntryID
    public let replacement: FXTransaction?
    let reversalPostingIDs: [PostingID]

    public init(original: JournalEntryID, replacement: FXTransaction? = nil,
                operationID: OperationID = OperationID(), reversalID: JournalEntryID = JournalEntryID(),
                reversalPostingIDs: [PostingID] = (0..<5).map { _ in PostingID() }) {
        self.original = original
        self.operationID = operationID
        self.reversalID = reversalID
        self.replacement = replacement
        self.reversalPostingIDs = reversalPostingIDs
    }
}
