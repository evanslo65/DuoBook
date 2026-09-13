import SwiftData

enum LedgerSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [StoredBook.self, StoredOperation.self] }
}

enum LedgerSchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { [StoredBook.self, StoredOperation.self, StoredAudit.self, StoredDraftRecord.self] }
}

enum LedgerMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [LedgerSchemaV1.self, LedgerSchemaV2.self] }

    static var stages: [MigrationStage] {
        [.custom(fromVersion: LedgerSchemaV1.self, toVersion: LedgerSchemaV2.self, willMigrate: nil) { context in
            for operation in try context.fetch(FetchDescriptor<StoredOperation>()) {
                context.insert(StoredAudit(operation: operation))
            }
            try context.save()
        }]
    }
}
