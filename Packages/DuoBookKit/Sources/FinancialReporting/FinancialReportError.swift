import FinancialCore

public enum FinancialReportError: Error, Equatable, Sendable {
    case missingFXQuote(Currency)
    case unbalancedTrialBalance
    case unbalancedBalanceSheet
    case invalidPresentationAccount(AccountID)
    case invalidLiquiditySplit(AccountID)
    case ambiguousCashFlow(JournalEntryID)
    case unclassifiedCashFlow(PostingID)
    case cashAllocationMismatch(JournalEntryID)
    case unreconciledCashFlow
}
