/// Serializes this process's local SwiftData writes across repository handles.
@globalActor
public actor LedgerStorageActor {
    public static let shared = LedgerStorageActor()
}
