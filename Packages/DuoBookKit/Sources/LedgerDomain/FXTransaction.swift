import FinancialCore
import Foundation

/// The original instructions for one foreign monetary event. Rates quote book currency per foreign unit.
public struct FXTransaction: Codable, Hashable, Sendable {
    public enum Action: String, Codable, CaseIterable, Sendable {
        case buy, sell, transfer, spend, borrow, repay
    }

    public struct Fee: Codable, Hashable, Sendable {
        public let cashAccount: AccountID
        public let expenseAccount: AccountID
        public let amount: Money

        public init(cashAccount: AccountID, expenseAccount: AccountID, amount: Money) {
            self.cashAccount = cashAccount
            self.expenseAccount = expenseAccount
            self.amount = amount
        }
    }

    public let id: JournalEntryID
    public let operationID: OperationID
    public let date: AccountingDate
    public let action: Action
    public let account: AccountID
    public let counterpart: AccountID
    public let amount: Money
    public let rate: Decimal?
    public let actualBaseAmount: Money?
    public let gainLoss: AccountID?
    public let fee: Fee?
    public let memo: String

    let postingIDs: [PostingID]

    public init(
        id: JournalEntryID = JournalEntryID(), operationID: OperationID = OperationID(),
        date: AccountingDate, action: Action, account: AccountID, counterpart: AccountID,
        amount: Money, rate: Decimal? = nil, actualBaseAmount: Money? = nil,
        gainLoss: AccountID? = nil, fee: Fee? = nil, memo: String = "",
        postingIDs: [PostingID] = (0..<5).map { _ in PostingID() }
    ) {
        self.id = id
        self.operationID = operationID
        self.date = date
        self.action = action
        self.account = account
        self.counterpart = counterpart
        self.amount = amount
        self.rate = rate
        self.actualBaseAmount = actualBaseAmount
        self.gainLoss = gainLoss
        self.fee = fee
        self.memo = memo
        self.postingIDs = postingIDs
    }
}
