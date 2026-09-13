import FinancialCore
import FinancialReporting
import LedgerDomain

public struct LedgerBook: Sendable {
    public let chart: ChartOfAccounts
    public let snapshot: LedgerSnapshot
    public let accountNames: [AccountID: String]
    public let fxQuotes: [FXQuote]
    public let planning: WorkspacePlanning
    public let portability: LedgerPortability

    package init(chart: ChartOfAccounts, snapshot: LedgerSnapshot, accountNames: [AccountID: String] = [:], fxQuotes: [FXQuote] = [],
                 planning: WorkspacePlanning = WorkspacePlanning(), portability: LedgerPortability = LedgerPortability()) {
        self.chart = chart
        self.snapshot = snapshot
        self.accountNames = accountNames
        self.fxQuotes = fxQuotes
        self.planning = planning
        self.portability = portability
    }
}
