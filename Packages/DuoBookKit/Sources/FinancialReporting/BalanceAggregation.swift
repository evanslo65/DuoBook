import FinancialCore
import Foundation
import LedgerDomain

/// Balances replayed from one ledger revision through an optional inclusive accounting date.
public struct BalanceAggregation: Sendable {
    public let revision: UInt64
    public let through: AccountingDate?
    /// Own postings only, including zero balances for unused posting accounts.
    public let directDebitPositiveBalances: [AccountID: Money]
    /// Each account's own balance and all of its descendants, counted once.
    public let debitPositiveBalances: [AccountID: Money]
    /// Rolled balances expressed on each account's normal side.
    public let normalBalances: [AccountID: Money]
    /// Own posting balances by account type, expressed on the type's standard normal side.
    public let typeTotals: [AccountType: Money]

    public init(snapshot: LedgerSnapshot, chart: ChartOfAccounts, through: AccountingDate? = nil) throws {
        try self.init(snapshot: snapshot, chart: chart, through: through, startingAt: nil, includeOpening: true)
    }

    init(
        snapshot: LedgerSnapshot, chart: ChartOfAccounts, through: AccountingDate?,
        startingAt: AccountingDate?, includeOpening: Bool
    ) throws {
        guard chart.ledgerID == snapshot.ledgerID else {
            throw BalanceAggregationError.ledgerMismatch(expected: snapshot.ledgerID, actual: chart.ledgerID)
        }

        // Exact decimal minor units let offsetting lines cancel before narrowing results to Money.
        var direct: [AccountID: Decimal] = [:]
        for entry in snapshot.entries {
            if let through, entry.effectiveDate > through { continue }
            if let startingAt, entry.effectiveDate < startingAt { continue }
            if !includeOpening, entry.kind == .opening { continue }
            for posting in entry.postings {
                _ = try chart.postingAccount(posting.accountID, in: snapshot.ledgerID)
                let amount = Decimal(posting.baseAmount.minorUnits)
                let movement = posting.side == .debit ? amount : -amount
                let current = direct[posting.accountID, default: .zero]
                direct[posting.accountID] = try Self.adding(current, movement)
            }
        }

        var rolled = direct
        var directBalances: [AccountID: Money] = [:]
        var rolledBalances: [AccountID: Money] = [:]
        var normalizedBalances: [AccountID: Money] = [:]
        var debitPositiveTypeTotals: [AccountType: Decimal] = [:]
        let currency = snapshot.baseCurrency

        for account in chart.accountsInRollupOrder {
            let id = account.id
            let total = rolled[id, default: .zero]
            if let parentID = account.parentID {
                rolled[parentID] = try Self.adding(rolled[parentID, default: .zero], total)
            }
            let overflow = BalanceAggregationError.accountOverflow(id)
            rolledBalances[id] = try Self.money(total, currency: currency, overflow: overflow)
            let normalized = account.classification.normalSide == .debit ? total : -total
            normalizedBalances[id] = try Self.money(normalized, currency: currency, overflow: overflow)

            if account.role == .posting {
                let own = direct[id, default: .zero]
                directBalances[id] = try Self.money(own, currency: currency, overflow: overflow)
                let type = account.classification.type
                debitPositiveTypeTotals[type] = try Self.adding(debitPositiveTypeTotals[type, default: .zero], own)
            }
        }

        var typeTotals: [AccountType: Money] = [:]
        for type in AccountType.allCases {
            let total = debitPositiveTypeTotals[type, default: .zero]
            let normalized = type.normalSide == .debit ? total : -total
            typeTotals[type] = try Self.money(normalized, currency: currency, overflow: BalanceAggregationError.typeOverflow(type))
        }

        self.revision = snapshot.revision
        self.through = through
        self.directDebitPositiveBalances = directBalances
        self.debitPositiveBalances = rolledBalances
        self.normalBalances = normalizedBalances
        self.typeTotals = typeTotals
    }

    static func adding(_ lhs: Decimal, _ rhs: Decimal) throws -> Decimal {
        var lhs = lhs
        var rhs = rhs
        var result = Decimal()
        guard NSDecimalAdd(&result, &lhs, &rhs, .plain) == .noError else {
            throw BalanceAggregationError.accumulationOverflow
        }
        return result
    }

    static func money(
        _ amount: Decimal, currency: Currency, overflow: any Error
    ) throws -> Money {
        guard amount >= Decimal(Int64.min), amount <= Decimal(Int64.max) else { throw overflow }
        return Money(minorUnits: NSDecimalNumber(decimal: amount).int64Value, currency: currency)
    }
}
