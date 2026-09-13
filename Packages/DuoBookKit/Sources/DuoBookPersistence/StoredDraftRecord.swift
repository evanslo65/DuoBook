import Foundation
import SwiftData

@Model
final class StoredDraftRecord {
    var ledgerID: UUID
    var id: UUID
    var payload: Data

    init(ledgerID: UUID, id: UUID, payload: Data) {
        self.ledgerID = ledgerID
        self.id = id
        self.payload = payload
    }
}
