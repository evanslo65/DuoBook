import FinancialCore

/// The initial nonzero positions and the designated posting account for opening equity.
public struct OpeningPositions: Equatable, Sendable {
    public let id: JournalEntryID
    public let operationID: OperationID
    public let effectiveDate: AccountingDate
    public let positions: [OpeningPosition]
    public let equityAccountID: AccountID
    public let equityPostingID: PostingID

    public init(
        id: JournalEntryID,
        operationID: OperationID,
        effectiveDate: AccountingDate,
        positions: [OpeningPosition],
        equityAccountID: AccountID,
        equityPostingID: PostingID
    ) {
        self.id = id
        self.operationID = operationID
        self.effectiveDate = effectiveDate
        self.positions = positions
        self.equityAccountID = equityAccountID
        self.equityPostingID = equityPostingID
    }

    func makeEntry(chart: ChartOfAccounts, baseCurrency: Currency) throws -> (entry: JournalEntry, cash: Money) {
        guard !positions.isEmpty else { throw OpeningPositionsError.emptyPositions }
        let equity = try chart.postingAccount(equityAccountID, in: chart.ledgerID)
        guard equity.classification.type == .equity else {
            throw OpeningPositionsError.invalidEquityAccount(equityAccountID)
        }

        let zero = Money(minorUnits: 0, currency: baseCurrency)
        var debits = zero
        var credits = zero
        var cash = zero
        var accountIDs: Set<AccountID> = []
        var postings: [Posting] = []

        for position in positions {
            let account = try chart.postingAccount(position.accountID, in: chart.ledgerID)
            let type = account.classification.type
            guard type == .asset || type == .liability else {
                throw OpeningPositionsError.invalidPositionAccount(account.id)
            }
            guard accountIDs.insert(account.id).inserted else {
                throw OpeningPositionsError.duplicatePosition(account.id)
            }
            let side = account.classification.normalSide
            postings.append(try Posting(
                id: position.postingID, ledgerID: chart.ledgerID, accountID: account.id, side: side,
                originalAmount: position.amount, baseAmount: position.amount, ledgerCurrency: baseCurrency, chart: chart
            ))
            do {
                switch side {
                case .debit: debits = try debits.adding(position.amount)
                case .credit: credits = try credits.adding(position.amount)
                }
            } catch MoneyError.overflow {
                throw JournalEntryValidationError.totalOverflow(side: side)
            }
            if account.isCash {
                cash = try cash.adding(position.amount)
            }
        }

        if debits != credits {
            let side: PostingSide = debits.minorUnits > credits.minorUnits ? .credit : .debit
            let amount = try side == .credit ? debits.subtracting(credits) : credits.subtracting(debits)
            postings.append(try Posting(
                id: equityPostingID, ledgerID: chart.ledgerID, accountID: equityAccountID, side: side,
                originalAmount: amount, baseAmount: amount, ledgerCurrency: baseCurrency, chart: chart
            ))
        }

        let entry = try JournalEntry(
            kind: .opening, id: id, operationID: operationID, ledgerID: chart.ledgerID,
            effectiveDate: effectiveDate, baseCurrency: baseCurrency, postings: postings, chart: chart
        )
        return (entry, cash)
    }
}
