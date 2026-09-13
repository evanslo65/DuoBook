import FinancialCore

/// A draft line can retain partial amounts and other input while it is edited.
public struct PostingDraft: Hashable, Identifiable, Sendable {
    public let id: PostingDraftID
    public var accountID: AccountID?
    public var side: PostingSide?
    public var originalAmount: Money?
    public var baseAmount: Money?
    public var cashFlow: PostingCashFlow?

    public init(
        id: PostingDraftID,
        accountID: AccountID? = nil,
        side: PostingSide? = nil,
        originalAmount: Money? = nil,
        baseAmount: Money? = nil,
        cashFlow: PostingCashFlow? = nil
    ) {
        self.id = id
        self.accountID = accountID
        self.side = side
        self.originalAmount = originalAmount
        self.baseAmount = baseAmount
        self.cashFlow = cashFlow
    }
}
