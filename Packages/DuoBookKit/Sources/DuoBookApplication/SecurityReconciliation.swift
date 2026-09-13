import FinancialCore
import Foundation

/// A broker statement position, reviewed separately from brokerage cash.
public struct SecurityReconciliation: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let holding: UUID
    public let date: AccountingDate
    public let quantity: Decimal
    public let statementCost: Money
    public let costExplanation: String
    public package(set) var bookCost: Money?
    public package(set) var reopenedAt: Date?

    public init(id: UUID = UUID(), holding: UUID, date: AccountingDate, quantity: Decimal,
                statementCost: Money, costExplanation: String = "") {
        self.id = id
        self.holding = holding
        self.date = date
        self.quantity = quantity
        self.statementCost = statementCost
        self.costExplanation = costExplanation
    }

    public func compare(to position: InvestmentPosition) throws -> Money {
        guard position.holding.id == holding, position.quantity == quantity else { throw PortabilityError.unexplainedDifference }
        guard statementCost.minorUnits >= 0, statementCost.currency == position.basis.currency else {
            throw PortabilityError.invalidHistory
        }
        return try statementCost.subtracting(position.basis)
    }
}

extension LedgerPortability {
    package func checkSecurities(_ planning: WorkspacePlanning, currency: Currency) throws {
        guard Set(securityStatements.map(\.id)).count == securityStatements.count else {
            throw PortabilityError.invalidHistory
        }
        let active = securityStatements.filter { $0.reopenedAt == nil }
        var positions: [AccountingDate: [UUID: InvestmentPosition]] = [:]
        var seen: [AccountingDate: Set<UUID>] = [:]
        for statement in active {
            guard seen[statement.date, default: []].insert(statement.holding).inserted else {
                throw PortabilityError.overlappingStatement
            }
            if positions[statement.date] == nil {
                positions[statement.date] = try Dictionary(uniqueKeysWithValues: planning.investments(through: statement.date, currency: currency)
                    .map { ($0.id, $0) })
            }
            guard let position = positions[statement.date]?[statement.holding],
                  position.quantity == statement.quantity, position.basis == statement.bookCost else {
                throw PortabilityError.lockedStatement
            }
            let difference = try statement.compare(to: position)
            guard difference.minorUnits == 0 || !statement.costExplanation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw PortabilityError.unexplainedDifference
            }
        }
    }
}
