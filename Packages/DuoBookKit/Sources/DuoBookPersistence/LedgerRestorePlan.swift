import FinancialCore
import Foundation

public struct LedgerRestorePlan: Sendable {
    public let currency: Currency
    public let entryCount: Int
    public let accountCount: Int
    public let draftCount: Int
    public let importCount: Int
    public let reconciliationCount: Int
    public var replacesExistingLedger: Bool { previous != nil }

    let archive: LedgerArchive
    let previous: LedgerArchive?
    let encryptedRecovery: Data?
}
