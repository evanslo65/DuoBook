import Foundation
import SwiftData

@Model
final class StoredAudit {
    var ledgerID: UUID
    var operationID: UUID
    var revision: Int64
    var kind: String
    var recordedAt: Date

    init(ledgerID: UUID, operationID: UUID, revision: Int64, kind: String, recordedAt: Date) {
        self.ledgerID = ledgerID
        self.operationID = operationID
        self.revision = revision
        self.kind = kind
        self.recordedAt = recordedAt
    }

    convenience init(operation: StoredOperation) {
        self.init(ledgerID: operation.ledgerID, operationID: operation.id, revision: operation.revision,
                  kind: operation.kind, recordedAt: operation.recordedAt)
    }
}
