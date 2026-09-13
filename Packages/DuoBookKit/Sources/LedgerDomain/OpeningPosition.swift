import FinancialCore

public struct OpeningPosition: Equatable, Sendable {
    public let postingID: PostingID
    public let accountID: AccountID
    /// Positive magnitude in the ledger's base currency.
    public let amount: Money

    public init(postingID: PostingID, accountID: AccountID, amount: Money) {
        self.postingID = postingID
        self.accountID = accountID
        self.amount = amount
    }
}
