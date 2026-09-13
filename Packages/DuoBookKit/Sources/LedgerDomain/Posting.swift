import FinancialCore

/// A validated line with historical amounts in its account and book currencies.
public struct Posting: Hashable, Identifiable, Sendable {
    public let id: PostingID
    public let ledgerID: LedgerID
    public let accountID: AccountID
    public let side: PostingSide
    public let originalAmount: Money
    public let baseAmount: Money
    public let cashFlow: PostingCashFlow?

    public init(
        id: PostingID,
        ledgerID: LedgerID,
        accountID: AccountID,
        side: PostingSide,
        originalAmount: Money,
        baseAmount: Money,
        ledgerCurrency: Currency,
        chart: ChartOfAccounts,
        cashFlow: PostingCashFlow? = nil
    ) throws {
        try self.init(id: id, ledgerID: ledgerID, accountID: accountID, side: side, originalAmount: originalAmount,
                      baseAmount: baseAmount, ledgerCurrency: ledgerCurrency, chart: chart,
                      cashFlow: cashFlow, permitsForeign: false)
    }

    init(
        id: PostingID, ledgerID: LedgerID, accountID: AccountID, side: PostingSide, originalAmount: Money,
        baseAmount: Money, ledgerCurrency: Currency, chart: ChartOfAccounts, cashFlow: PostingCashFlow?,
        permitsForeign: Bool
    ) throws {
        let account = try chart.postingAccount(accountID, in: ledgerID)

        guard originalAmount.minorUnits > 0 else {
            throw PostingValidationError.nonpositiveOriginalAmount
        }
        guard baseAmount.minorUnits > 0 else {
            throw PostingValidationError.nonpositiveBaseAmount
        }
        let accountCurrency = account.currency ?? ledgerCurrency
        guard accountCurrency == ledgerCurrency || permitsForeign else { throw FXError.invalidAccounts }
        guard originalAmount.currency == accountCurrency else {
            throw PostingValidationError.originalCurrencyMismatch(expected: accountCurrency, actual: originalAmount.currency)
        }
        guard baseAmount.currency == ledgerCurrency else {
            throw PostingValidationError.baseCurrencyMismatch(expected: ledgerCurrency, actual: baseAmount.currency)
        }
        guard accountCurrency != ledgerCurrency || originalAmount.minorUnits == baseAmount.minorUnits else {
            throw PostingValidationError.sameCurrencyAmountMismatch(
                original: originalAmount.minorUnits, base: baseAmount.minorUnits
            )
        }

        if let cashFlow {
            guard !account.isCash else { throw PostingValidationError.cashFlowOnCashAccount }
            if let share = cashFlow.cashMinorUnits {
                guard (0...baseAmount.minorUnits).contains(share) else {
                    throw PostingValidationError.invalidCashAllocation
                }
            }
        }

        self.id = id
        self.ledgerID = ledgerID
        self.accountID = accountID
        self.side = side
        self.originalAmount = originalAmount
        self.baseAmount = baseAmount
        self.cashFlow = cashFlow
    }
}
