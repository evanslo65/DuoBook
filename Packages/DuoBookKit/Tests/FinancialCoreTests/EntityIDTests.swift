import Foundation
import FinancialCore
import Testing

struct EntityIDTests {
    @Test func preservesUUIDAcrossStorage() throws {
        let uuid = UUID()
        let encoded = try JSONEncoder().encode(uuid)
        let decoded = try JSONDecoder().decode(JournalEntryID.self, from: encoded)
        #expect(decoded.rawValue == uuid)
        #expect(try JSONEncoder().encode(decoded) == encoded)
    }

    @Test func rejectsMalformedUUIDs() {
        for value in ["null", "123", #""bad-id""#, "{}"] {
            #expect(throws: DecodingError.self) {
                try JSONDecoder().decode(AccountID.self, from: Data(value.utf8))
            }
        }
    }

    @Test func identityIsStableWithinOneType() {
        let id = PostingID()
        let restored = PostingID(rawValue: id.rawValue)
        #expect(Set([id, restored]).count == 1)
        #expect(PostingID() != id)
    }

    @Test func entityTypesStayDistinctEvenWithIdenticalUUIDs() {
        let uuid = UUID()
        let ids: Set<AnyHashable> = [
            LedgerID(rawValue: uuid),
            AccountID(rawValue: uuid),
            AccountClassificationID(rawValue: uuid),
            JournalEntryID(rawValue: uuid),
            PostingID(rawValue: uuid),
            JournalDraftID(rawValue: uuid),
            PostingDraftID(rawValue: uuid),
            AccountingPeriodID(rawValue: uuid),
            ExchangeRateID(rawValue: uuid),
            ReconciliationID(rawValue: uuid),
            ReconciliationLinkID(rawValue: uuid),
            AuditEventID(rawValue: uuid),
            OperationID(rawValue: uuid),
        ]
        #expect(ids.count == 13)
    }
}
