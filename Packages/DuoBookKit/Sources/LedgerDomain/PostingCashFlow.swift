/// Classification of a noncash counterpart. An explicit share identifies how much
/// of the posting moved cash when the entry also contains noncash amounts.
public struct PostingCashFlow: Codable, Hashable, Sendable {
    public let activity: CashFlowActivity
    public let cashMinorUnits: Int64?

    public init(activity: CashFlowActivity, cashMinorUnits: Int64? = nil) {
        self.activity = activity
        self.cashMinorUnits = cashMinorUnits
    }
}
