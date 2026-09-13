import FinancialCore
import FinancialReporting
import Foundation
import LedgerDomain

public enum WorkspacePlanChange: Sendable {
    case holding(InvestmentHolding), quote(InvestmentQuote), card(CardPlan), loan(LoanPlan)
    case goal(SavingsGoal), budget(SpendingBudget), recurring(RecurringTransaction)
}

public struct WorkspacePlanning: Codable, Equatable, Sendable {
    public private(set) var holdings: [InvestmentHolding] = []
    public private(set) var quotes: [InvestmentQuote] = []
    public private(set) var cards: [CardPlan] = []
    public private(set) var loans: [LoanPlan] = []
    public private(set) var goals: [SavingsGoal] = []
    public private(set) var budgets: [SpendingBudget] = []
    public private(set) var recurring: [RecurringTransaction] = []
    public private(set) var activities: [WorkspaceActivity] = []

    public init() {}

    package mutating func update(_ change: WorkspacePlanChange, chart: ChartOfAccounts, snapshot: LedgerSnapshot,
                                asOf: AccountingDate) throws {
        switch change {
        case .holding(let holding):
            Self.upsert(holding, in: &holdings)
        case .quote(let quote):
            if let i = quotes.firstIndex(where: { $0.security == quote.security && $0.date == quote.date }) { quotes[i] = quote }
            else { quotes.append(quote) }
        case .card(let card): Self.upsert(card, in: &cards)
        case .loan(let loan): Self.upsert(loan, in: &loans)
        case .goal(let goal):
            let prior = goals.first { $0.id == goal.id }
            Self.upsert(goal, in: &goals)
            if prior?.account != goal.account || (prior?.allocation.minorUnits ?? 0) < goal.allocation.minorUnits {
                let available = try allocationShortfall(for: goal.account, in: snapshot, chart: chart, asOf: asOf)
                guard available.minorUnits == 0 else { throw PlanningError.insufficientAllocation }
            }
        case .budget(let budget): Self.upsert(budget, in: &budgets)
        case .recurring(let template): Self.upsert(template, in: &recurring)
        }
        try validatePlans(chart: chart, currency: snapshot.baseCurrency)
    }

    private static func upsert<T: Identifiable>(_ value: T, in values: inout [T]) {
        if let i = values.firstIndex(where: { $0.id == value.id }) { values[i] = value }
        else { values.append(value) }
    }

    package mutating func append(_ activity: WorkspaceActivity) { activities.append(activity) }

    package func validatePlans(chart: ChartOfAccounts, currency: Currency) throws {
        let builder = ActivityJournal(chart: chart, currency: currency)
        guard Set(holdings.map(\.id)).count == holdings.count, Set(holdings.map(\.account)).count == holdings.count,
              Set(cards.map(\.id)).count == cards.count,
              Set(loans.map(\.id)).count == loans.count, Set(loans.map(\.account)).count == loans.count,
              Set(goals.map(\.id)).count == goals.count, Set(budgets.map(\.id)).count == budgets.count,
              Set(recurring.map(\.id)).count == recurring.count,
              Set(cards.map(\.account)).isDisjoint(with: loans.map(\.account)) else { throw PlanningError.invalidPlan }
        var instruments: [String: InvestmentSecurity.Kind] = [:]
        for holding in holdings {
            let account = try builder.account(holding.account, type: .asset)
            guard !account.isCash, !holding.security.symbol.isEmpty, !holding.security.exchange.isEmpty,
                  !holding.broker.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  instruments[holding.security.id].map({ $0 == holding.security.kind }) != false else {
                throw PlanningError.invalidPlan
            }
            instruments[holding.security.id] = holding.security.kind
        }
        for quote in quotes {
            guard instruments[quote.security] != nil, !quote.price.isNaN, quote.price > 0 else { throw PlanningError.invalidPlan }
        }
        for card in cards {
            _ = try builder.account(card.account, type: .liability)
            try builder.valid(card.limit)
            try builder.valid(card.minimum, zero: true)
            guard card.statementThrough <= card.due, card.minimum.minorUnits <= card.limit.minorUnits else { throw PlanningError.invalidPlan }
        }
        for loan in loans {
            _ = try builder.account(loan.account, type: .liability)
            try builder.valid(loan.amount)
            guard !loan.annualRate.isNaN, (0...1).contains(loan.annualRate),
                  (1...600).contains(loan.installments) else { throw PlanningError.invalidPlan }
            _ = try loan.firstDue.monthOffset(loan.installments - 1)
        }
        for goal in goals {
            try builder.valid(goal.target)
            try builder.valid(goal.allocation, zero: true)
            guard try builder.account(goal.account, type: .asset).isCash,
                  !goal.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw PlanningError.invalidPlan }
        }
        for budget in budgets {
            guard chart.accountsInRollupOrder.contains(where: { $0.id == budget.account && $0.classification.type == .expense }) else {
                throw PlanningError.invalidAccount
            }
            try builder.valid(budget.limit)
        }
        for rule in recurring {
            let debit = try builder.account(rule.debit)
            let credit = try builder.account(rule.credit)
            guard debit.id != credit.id, !rule.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  (debit.isCash && credit.classification.type == .income) ||
                  (credit.isCash && debit.classification.type == .expense) ||
                  (debit.isCash && credit.isCash) else { throw PlanningError.invalidPlan }
            try builder.valid(rule.amount)
        }
    }

    public func spent(on budget: SpendingBudget, in snapshot: LedgerSnapshot, chart: ChartOfAccounts,
                      through cutoff: AccountingDate? = nil) throws -> Money {
        let last = min(cutoff ?? budget.period.end, budget.period.end)
        let parents = Dictionary(uniqueKeysWithValues: chart.accountsInRollupOrder.compactMap {
            account in account.parentID.map { (account.id, $0) }
        })
        var eligible: Set<AccountID> = [budget.account]
        for account in chart.accountsInRollupOrder.reversed() where account.classification.type == .expense {
            if let parent = parents[account.id], eligible.contains(parent) { eligible.insert(account.id) }
        }
        var spent = Money(minorUnits: 0, currency: snapshot.baseCurrency)
        for entry in snapshot.entries where entry.kind != .opening && entry.effectiveDate >= budget.period.start && entry.effectiveDate <= last {
            for line in entry.postings where eligible.contains(line.accountID) {
                spent = try line.side == .debit ? spent.adding(line.baseAmount) : spent.subtracting(line.baseAmount)
            }
        }
        return spent
    }

    public func allocationShortfall(for account: AccountID, in snapshot: LedgerSnapshot,
                                    chart: ChartOfAccounts, asOf: AccountingDate) throws -> Money {
        let zero = Money(minorUnits: 0, currency: snapshot.baseCurrency)
        let total = try goals.filter { $0.account == account }.reduce(zero) { try $0.adding($1.allocation) }
        let balances = try BalanceAggregation(snapshot: snapshot, chart: chart, through: asOf)
        let available = max(0, balances.directDebitPositiveBalances[account]?.minorUnits ?? 0)
        return Money(minorUnits: max(0, total.minorUnits - available), currency: snapshot.baseCurrency)
    }

    public func isConfirmed(_ template: UUID, on date: AccountingDate) -> Bool {
        activities.contains {
            guard $0.date == date, case .occurrence(let id, _, _, _) = $0.event else { return false }
            return id == template
        }
    }
}
