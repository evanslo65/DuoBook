import FinancialCore
import LedgerDomain

public struct FXCorrectionPreview: Sendable {
    public let originalDate: AccountingDate
    public let replacementDate: AccountingDate?
    public let recalculatedEntries: [JournalEntryID]

    let ledger: LedgerArchive
    let correction: FXCorrection
}
