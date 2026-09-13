import FinancialCore

public struct LedgerAccount: Hashable, Sendable {
    public let id: AccountID
    public let ledgerID: LedgerID
    public let classification: AccountClassification
    public let role: AccountRole
    public let parentID: AccountID?
    public let isCash: Bool
    /// Nil uses the book currency.
    public let currency: Currency?

    public init(
        id: AccountID,
        ledgerID: LedgerID,
        classification: AccountClassification,
        role: AccountRole,
        parentID: AccountID? = nil,
        isCash: Bool = false,
        currency: Currency? = nil
    ) {
        self.id = id
        self.ledgerID = ledgerID
        self.classification = classification
        self.role = role
        self.parentID = parentID
        self.isCash = isCash
        self.currency = currency
    }
}
