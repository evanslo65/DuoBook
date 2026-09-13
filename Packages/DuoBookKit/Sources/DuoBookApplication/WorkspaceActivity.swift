import FinancialCore
import Foundation
import LedgerDomain

/// Instructions kept with the book. Monetary activity is paired with one balanced journal entry.
public struct WorkspaceActivity: Identifiable, Codable, Equatable, Sendable {
    public enum Event: Codable, Equatable, Sendable {
        case buy(UUID, Decimal, Money, Money, AccountID)
        case sell(UUID, Decimal, Money, Money, AccountID, AccountID)
        case split(String, Int, Int)
        case transfer(UUID, UUID, Decimal)
        case dividend(UUID, Money, Money, AccountID, AccountID, AccountID)
        case cardCharge(AccountID, AccountID, Money)
        case cardRefund(UUID, Money)
        case cardPayment(AccountID, AccountID, Money, investing: Money? = nil)
        case loanDraw(UUID, AccountID)
        case loanPayment(UUID, AccountID, AccountID, principal: Money, interest: Money, penalty: Money)
        case regular(AccountID, AccountID, Money)
        case occurrence(UUID, AccountID, AccountID, Money)
    }

    public let id: UUID
    public let date: AccountingDate
    public let event: Event
    public let memo: String
    package let postingIDs: [PostingID]

    public var operationID: OperationID { OperationID(rawValue: id) }
    public var entryID: JournalEntryID { JournalEntryID(rawValue: id) }

    public init(id: UUID = UUID(), date: AccountingDate, event: Event, memo: String = "") {
        self.id = id
        self.date = date
        self.event = event
        self.memo = memo
        postingIDs = (0..<5).map { _ in PostingID() }
    }
}
