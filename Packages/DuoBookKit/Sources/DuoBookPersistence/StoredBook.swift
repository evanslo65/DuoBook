import Foundation
import SwiftData

@Model
final class StoredBook {
    var id: UUID
    var currency: String
    var chart: Data
    var revision: Int64

    init(id: UUID, currency: String, chart: Data, revision: Int64 = 0) {
        self.id = id
        self.currency = currency
        self.chart = chart
        self.revision = revision
    }
}
