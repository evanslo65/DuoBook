import FinancialCore
import Foundation

public struct LedgerAuditEvent: Equatable, Sendable {
    public let operationID: OperationID
    public let revision: UInt64
    public let kind: LedgerCommand.Kind
    public let recordedAt: Date

    package init(operationID: OperationID, revision: UInt64, kind: LedgerCommand.Kind, recordedAt: Date) {
        self.operationID = operationID
        self.revision = revision
        self.kind = kind
        self.recordedAt = recordedAt
    }
}
