import FinancialCore
import Foundation
import LedgerDomain

extension LedgerReports {
    typealias RawLiquidity = (current: Decimal, noncurrent: Decimal, unclassified: Decimal)

    static func validate(_ presentation: ReportPresentation, chart: ChartOfAccounts) throws {
        let accounts = Set(presentation.liquidity.keys)
            .union(presentation.incomeCategories.keys).union(presentation.creditCards)
        for id in accounts {
            let account = try chart.postingAccount(id, in: chart.ledgerID)
            let type = account.classification.type
            if presentation.liquidity[id] != nil, type != .asset && type != .liability {
                throw FinancialReportError.invalidPresentationAccount(id)
            }
            if presentation.incomeCategories[id] != nil, type != .income && type != .expense {
                throw FinancialReportError.invalidPresentationAccount(id)
            }
            if presentation.creditCards.contains(id), type != .liability {
                throw FinancialReportError.invalidPresentationAccount(id)
            }
        }
    }

    func liquidityDetails(
        _ accounts: BalanceAggregation
    ) throws -> (assets: BalanceSheet.LiquidityTotals, liabilities: BalanceSheet.LiquidityTotals, overpayments: Money) {
        var byType: [AccountType: RawLiquidity] = [:]
        var overpayments: Decimal = .zero
        for account in chart.accountsInRollupOrder where account.role == .posting {
            let type = account.classification.type
            guard type == .asset || type == .liability else { continue }
            let debitPositive = Decimal(accounts.directDebitPositiveBalances[account.id]?.minorUnits ?? 0)
            let amount = type.normalSide == .debit ? debitPositive : -debitPositive
            if presentation.creditCards.contains(account.id), amount < .zero {
                overpayments = try BalanceAggregation.adding(overpayments, -amount)
                continue
            }

            var subtotals = byType[type, default: (.zero, .zero, .zero)]
            switch presentation.liquidity[account.id] {
            case .current:
                subtotals.current = try BalanceAggregation.adding(subtotals.current, amount)
            case .noncurrent:
                subtotals.noncurrent = try BalanceAggregation.adding(subtotals.noncurrent, amount)
            case .split(let portion):
                let current = Decimal(portion.minorUnits)
                guard portion.currency == snapshot.baseCurrency,
                      min(Decimal.zero, amount) <= current, current <= max(Decimal.zero, amount) else {
                    throw FinancialReportError.invalidLiquiditySplit(account.id)
                }
                let noncurrent = try BalanceAggregation.adding(amount, -current)
                subtotals.current = try BalanceAggregation.adding(subtotals.current, current)
                subtotals.noncurrent = try BalanceAggregation.adding(subtotals.noncurrent, noncurrent)
            case nil:
                if account.isCash || presentation.creditCards.contains(account.id) {
                    subtotals.current = try BalanceAggregation.adding(subtotals.current, amount)
                } else {
                    subtotals.unclassified = try BalanceAggregation.adding(subtotals.unclassified, amount)
                }
            }
            byType[type] = subtotals
        }
        var assets = byType[.asset, default: (.zero, .zero, .zero)]
        assets.current = try BalanceAggregation.adding(assets.current, overpayments)
        return try (liquidityTotals(assets), liquidityTotals(byType[.liability, default: (.zero, .zero, .zero)]), money(overpayments))
    }

    private func liquidityTotals(_ values: RawLiquidity) throws -> BalanceSheet.LiquidityTotals {
        try BalanceSheet.LiquidityTotals(
            current: money(values.current), noncurrent: money(values.noncurrent), unclassified: money(values.unclassified)
        )
    }

    func incomeCategories(_ accounts: BalanceAggregation) throws -> [ReportPresentation.IncomeCategory: IncomeStatement.CategoryTotals] {
        var subtotals: [ReportPresentation.IncomeCategory: (income: Decimal, expenses: Decimal)] = [:]
        for account in chart.accountsInRollupOrder where account.role == .posting {
            let type = account.classification.type
            guard type == .income || type == .expense else { continue }
            let debitPositive = Decimal(accounts.directDebitPositiveBalances[account.id]?.minorUnits ?? 0)
            let category = presentation.incomeCategories[account.id] ?? .regular
            var totals = subtotals[category, default: (.zero, .zero)]
            if type == .income {
                totals.income = try BalanceAggregation.adding(totals.income, -debitPositive)
            } else {
                totals.expenses = try BalanceAggregation.adding(totals.expenses, debitPositive)
            }
            subtotals[category] = totals
        }
        var result: [ReportPresentation.IncomeCategory: IncomeStatement.CategoryTotals] = [:]
        for category in ReportPresentation.IncomeCategory.allCases {
            let totals = subtotals[category, default: (.zero, .zero)]
            result[category] = try IncomeStatement.CategoryTotals(
                income: money(totals.income), expenses: money(totals.expenses),
                netIncome: money(BalanceAggregation.adding(totals.income, -totals.expenses))
            )
        }
        return result
    }
}
