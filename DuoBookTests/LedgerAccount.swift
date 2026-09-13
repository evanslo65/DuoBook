import Foundation

struct LedgerAccount: Identifiable {
    let id: UUID
    let name: String
    let kind: AccountKind

    init(id: UUID = UUID(), name: String, kind: AccountKind) {
        self.id = id
        self.name = name
        self.kind = kind
    }
}
