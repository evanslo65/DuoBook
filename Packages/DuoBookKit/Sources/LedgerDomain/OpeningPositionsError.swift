import FinancialCore

public enum OpeningPositionsError: Error, Equatable, Sendable {
    case mustBeFirst
    case emptyPositions
    case invalidEquityAccount(AccountID)
    case invalidPositionAccount(AccountID)
    case duplicatePosition(AccountID)
}
