import FinancialCore
import Foundation

/// Logical records, independent of SQLite and its sidecar files.
struct LedgerArchive: Codable, Equatable, Sendable {
    struct Operation: Codable, Equatable, Sendable {
        let id: UUID
        let revision: Int64
        let kind: String
        let payload: Data
        let payloadVersion: Int
        let recordedAt: Date

        init(id: UUID, revision: Int64, kind: String, payload: Data, payloadVersion: Int, recordedAt: Date) {
            self.id = id
            self.revision = revision
            self.kind = kind
            self.payload = payload
            self.payloadVersion = payloadVersion
            self.recordedAt = recordedAt
        }

        init(_ operation: StoredOperation) {
            id = operation.id
            revision = operation.revision
            kind = operation.kind
            payload = operation.payload
            payloadVersion = operation.payloadVersion
            recordedAt = operation.recordedAt
        }
    }

    struct Audit: Codable, Equatable, Sendable {
        let operationID: UUID
        let revision: Int64
        let kind: String
        let recordedAt: Date

        init(_ operation: Operation) {
            operationID = operation.id
            revision = operation.revision
            kind = operation.kind
            recordedAt = operation.recordedAt
        }

        init(_ audit: StoredAudit) {
            operationID = audit.operationID
            revision = audit.revision
            kind = audit.kind
            recordedAt = audit.recordedAt
        }
    }

    struct Draft: Codable, Equatable, Sendable {
        let id: UUID
        let payload: Data

        init(id: UUID, payload: Data) {
            self.id = id
            self.payload = payload
        }

        init(_ draft: StoredDraftRecord) {
            id = draft.id
            payload = draft.payload
        }
    }

    let version: Int
    let ledgerID: LedgerID
    let currency: String
    let chart: Data
    let revision: Int64
    let operations: [Operation]
    let audit: [Audit]
    let drafts: [Draft]
}
