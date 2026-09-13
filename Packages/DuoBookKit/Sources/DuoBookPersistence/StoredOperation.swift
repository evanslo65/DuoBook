import Foundation
import SwiftData

@Model
final class StoredOperation {
    var ledgerID: UUID
    var id: UUID
    var revision: Int64
    var kind: String
    var payload: Data
    var payloadVersion: Int
    var recordedAt: Date

    init(ledgerID: UUID, id: UUID, revision: Int64, kind: String, payload: Data, recordedAt: Date) {
        self.ledgerID = ledgerID
        self.id = id
        self.revision = revision
        self.kind = kind
        self.payload = payload
        self.payloadVersion = 1
        self.recordedAt = recordedAt
    }
}
