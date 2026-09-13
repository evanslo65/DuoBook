import DuoBookApplication
@testable import DuoBookPersistence
import FinancialCore
import FinancialReporting
import Foundation
import LedgerDomain
import Testing

struct SpecializedWorkflowTests {
    @Test func investmentTradeSplitAndSaleReconcileWithPostedCashAfterReopen() async throws {
        let f = try await Fixture.make()
        let security = InvestmentSecurity(symbol: "INDEX", exchange: "NYSE", kind: .etf)
        let holding = InvestmentHolding(security: security, broker: "Broker", account: f.asset)
        try await f.repo.savePlan(.holding(holding), to: f.id)
        let purchase = WorkspaceActivity(date: f.jan, event: .buy(holding.id, 10, f.money(100_000), f.money(500), f.cash))
        _ = try await f.repo.recordActivity(purchase, in: f.id)
        let split = WorkspaceActivity(date: f.jan, event: .split(security.id, 2, 1))
        _ = try await f.repo.recordActivity(split, in: f.id)
        let sale = WorkspaceActivity(date: f.feb, event: .sell(holding.id, 10, f.money(60_000), f.money(100), f.cash, f.income))
        let receipt = try await f.repo.recordActivity(sale, in: f.id)
        let reopened = try await SwiftDataLedgerRepository(url: f.url)
        let book = try await reopened.load(f.id)
        let positions = try book.planning.investments(through: f.feb, currency: .usd)
        #expect(positions.first?.quantity == 10)
        #expect(positions.first?.basis == f.money(50_250))
        #expect(positions.first?.realized == f.money(9_650))
        #expect(book.snapshot.debitPositiveBalances[f.asset] == f.money(50_250))
        #expect(try await reopened.recordActivity(sale, in: f.id) == receipt)
    }

    @Test func budgetsAndGoalsStayVirtualAndRecurringPostsOnlyUponConfirmation() async throws {
        let f = try await Fixture.make()
        let goal = SavingsGoal(name: "Emergency", target: f.money(50_000), due: f.feb, account: f.cash, allocation: f.money(10_000))
        let salary = WorkspaceActivity(date: f.jan, event: .regular(f.cash, f.income, f.money(20_000)))
        _ = try await f.repo.recordActivity(salary, in: f.id)
        try await f.repo.savePlan(.goal(goal), to: f.id)
        let excessive = SavingsGoal(name: "Second", target: f.money(50_000), due: f.feb, account: f.cash, allocation: f.money(10_001))
        await #expect(throws: PlanningError.insufficientAllocation) { try await f.repo.savePlan(.goal(excessive), to: f.id) }
        let period = try AccountingPeriod(start: f.jan, end: f.feb)
        let budget = SpendingBudget(account: f.expense, limit: f.money(7_000), period: period)
        try await f.repo.savePlan(.budget(budget), to: f.id)
        let recurring = RecurringTransaction(name: "Rent", start: f.jan, frequency: .monthly,
                                             debit: f.expense, credit: f.cash, amount: f.money(2_000))
        try await f.repo.savePlan(.recurring(recurring), to: f.id)
        let before = try await f.repo.load(f.id)
        #expect(before.snapshot.revision == 1)
        await #expect(throws: PlanningError.futureOccurrence) {
            try await f.repo.confirmOccurrence(recurring.id, date: f.feb, asOf: f.jan, in: f.id)
        }
        let post = try await f.repo.confirmOccurrence(recurring.id, date: f.feb, asOf: f.feb, in: f.id)
        #expect(try await f.repo.confirmOccurrence(recurring.id, date: f.feb, asOf: f.feb, in: f.id) == post)
        let after = try await f.repo.load(f.id)
        #expect(after.snapshot.revision == 2)
        #expect(try after.planning.spent(on: budget, in: after.snapshot, chart: after.chart) == f.money(2_000))
        _ = try await f.repo.recordActivity(WorkspaceActivity(date: f.feb, event: .regular(f.expense, f.cash, f.money(15_000))), in: f.id)
        let withdrawal = try await f.repo.load(f.id)
        #expect(try withdrawal.planning.allocationShortfall(for: f.cash, in: withdrawal.snapshot, chart: withdrawal.chart,
                                                            asOf: f.feb) == f.money(7_000))
    }

    @Test func brokerTransferKeepsCostAndQuoteDateAndDividendCashIsNetOfTax() async throws {
        let f = try await Fixture.make()
        let second = LedgerAccount(id: AccountID(), ledgerID: f.id, classification: .init(type: .asset), role: .posting)
        try await f.repo.addAccount(second, named: "Second broker", to: f.id)
        let stock = InvestmentSecurity(symbol: "ONE", exchange: "NYSE", kind: .stock)
        let source = InvestmentHolding(security: stock, broker: "First", account: f.asset)
        let target = InvestmentHolding(security: stock, broker: "Second", account: second.id)
        try await f.repo.savePlan(.holding(source), to: f.id)
        try await f.repo.savePlan(.holding(target), to: f.id)
        try await f.repo.savePlan(.quote(InvestmentQuote(security: stock.id, date: f.feb, price: 20)), to: f.id)
        _ = try await f.repo.recordActivity(WorkspaceActivity(date: f.jan, event: .buy(source.id, 4, f.money(4_000), f.money(100), f.cash)), in: f.id)
        _ = try await f.repo.recordActivity(WorkspaceActivity(date: f.jan, event: .transfer(source.id, target.id, 1.5)), in: f.id)
        _ = try await f.repo.recordActivity(WorkspaceActivity(date: f.feb, event: .dividend(target.id, f.money(500), f.money(100),
                                                                                       f.cash, f.income, f.expense)), in: f.id)
        let book = try await f.repo.load(f.id)
        let january = try book.planning.investments(through: f.jan, currency: .usd)
        #expect(january.allSatisfy { $0.marketValue == nil })
        let february = try book.planning.investments(through: f.feb, currency: .usd)
        let moved = try #require(february.first { $0.id == target.id })
        #expect(moved.quantity == 1.5)
        #expect(moved.basis == f.money(1_538))
        #expect(moved.marketValue == f.money(3_000))
        #expect(moved.dividends == f.money(400))
        let report = try LedgerReports(snapshot: book.snapshot, chart: book.chart)
        #expect(try report.cashFlowStatement(in: AccountingPeriod(start: f.feb, end: f.feb)).operating.net == f.money(400))
    }

    @Test func cardPaymentAllocatesOutstandingCategoriesAndRefundRecognizesItsOwnMonth() async throws {
        let f = try await Fixture.make()
        try await f.repo.savePlan(.card(CardPlan(account: f.liability, limit: f.money(20_000),
                                               statementThrough: f.jan, due: f.feb, minimum: f.money(1_000))), to: f.id)
        let purchase = WorkspaceActivity(date: f.jan, event: .cardCharge(f.liability, f.expense, f.money(7_000)))
        _ = try await f.repo.recordActivity(purchase, in: f.id)
        _ = try await f.repo.recordActivity(WorkspaceActivity(date: f.jan, event: .cardCharge(f.liability, f.asset, f.money(3_000))), in: f.id)
        _ = try await f.repo.recordActivity(WorkspaceActivity(date: f.feb, event: .cardPayment(f.liability, f.cash, f.money(6_000))), in: f.id)
        _ = try await f.repo.recordActivity(WorkspaceActivity(date: f.feb, event: .cardRefund(purchase.id, f.money(500))), in: f.id)
        await #expect(throws: PlanningError.invalidAmount) {
            try await f.repo.recordActivity(WorkspaceActivity(date: f.feb, event: .cardRefund(purchase.id, f.money(6_501))), in: f.id)
        }
        let book = try await f.repo.load(f.id)
        let feb = try AccountingPeriod(start: f.feb, end: f.feb)
        let reports = try LedgerReports(snapshot: book.snapshot, chart: book.chart)
        let cash = try reports.cashFlowStatement(in: feb)
        #expect(cash.operating.net == f.money(-4_200))
        #expect(cash.investing.net == f.money(-1_800))
        #expect(try reports.incomeStatement(in: feb).expenses == f.money(-500))
        #expect(book.snapshot.debitPositiveBalances[f.liability] == f.money(-3_500))
        try await f.repo.checkIntegrity(of: f.id)
    }

    @Test func basicLoanClosesRoundingResidualAndPreservesActualAllocationsInBackup() async throws {
        let f = try await Fixture.make()
        let loan = LoanPlan(account: f.liability, amount: f.money(10_000), annualRate: 0,
                            firstDue: f.jan, installments: 3)
        try await f.repo.savePlan(.loan(loan), to: f.id)
        let schedule = try loan.schedule()
        #expect(schedule.map(\.principal.minorUnits) == [3333, 3333, 3334])
        #expect(schedule.map(\.date.day) == [31, 28, 31])
        #expect(schedule.last?.remaining == f.money(0))
        _ = try await f.repo.recordActivity(WorkspaceActivity(date: f.jan, event: .loanDraw(loan.id, f.cash)), in: f.id)
        let payment = WorkspaceActivity(date: f.feb, event: .loanPayment(loan.id, f.cash, f.expense,
                                               principal: f.money(4_000), interest: f.money(300), penalty: f.money(100)))
        _ = try await f.repo.recordActivity(payment, in: f.id)
        let backup = try await f.repo.encryptedBackup(of: f.id, password: "test recovery password")
        let target = try await SwiftDataLedgerRepository(url: URL.temporaryDirectory.appending(path: "\(UUID()).store"))
        let plan = try await target.prepareRestore(backup, password: "test recovery password", ledgerID: f.id)
        try await target.restore(plan)
        let recovered = try await target.load(f.id)
        #expect(recovered.planning.loans == [loan])
        #expect(recovered.planning.activities.last == payment)
        #expect(recovered.snapshot.debitPositiveBalances[f.liability] == f.money(-6_000))
        let reports = try LedgerReports(snapshot: recovered.snapshot, chart: recovered.chart)
        let flows = try reports.cashFlowStatement(in: AccountingPeriod(start: f.feb, end: f.feb))
        #expect(flows.financing.net == f.money(-4_000))
        #expect(flows.operating.net == f.money(-400))
    }

    @Test func trackedActivityRollsBackBothRecordsAndPosting() async throws {
        let f = try await Fixture.make()
        let holding = InvestmentHolding(security: InvestmentSecurity(symbol: "ONE", exchange: "NYSE", kind: .stock),
                                        broker: "Broker", account: f.asset)
        try await f.repo.savePlan(.holding(holding), to: f.id)
        let failure = try await SwiftDataLedgerRepository(url: f.url, fault: { if $0 == .beforeSave { throw Failure.rollback } })
        let buy = WorkspaceActivity(date: f.jan, event: .buy(holding.id, 1.125, f.money(100), f.money(1), f.cash))
        await #expect(throws: Failure.rollback) { try await failure.recordActivity(buy, in: f.id) }
        let read = try await SwiftDataLedgerRepository(url: f.url)
        let after = try await read.load(f.id)
        #expect(after.planning.activities.isEmpty)
        #expect(after.snapshot.revision == 0)
        _ = try await read.recordActivity(buy, in: f.id)
        await #expect(throws: PlanningError.insufficientHolding) {
            try await read.recordActivity(WorkspaceActivity(date: f.feb, event: .sell(holding.id, 2, f.money(200), f.money(0),
                                                                                       f.cash, f.income)), in: f.id)
        }
        #expect(try await read.load(f.id).snapshot.revision == 1)
    }

    private enum Failure: Error { case rollback }

    private struct Fixture {
        let id: LedgerID
        let url: URL
        let repo: SwiftDataLedgerRepository
        let cash: AccountID
        let asset: AccountID
        let income: AccountID
        let expense: AccountID
        let liability: AccountID
        let jan: AccountingDate
        let feb: AccountingDate

        func money(_ units: Int64) -> Money { Money(minorUnits: units, currency: .usd) }

        static func make() async throws -> Self {
            let url = URL.temporaryDirectory.appending(path: "\(UUID()).store")
            let repo = try await SwiftDataLedgerRepository(url: url)
            let id = LedgerID()
            let accounts = [AccountType.asset, .asset, .income, .expense, .liability].enumerated().map { index, type in
                LedgerAccount(id: AccountID(), ledgerID: id, classification: .init(type: type), role: .posting, isCash: index == 0)
            }
            try await repo.create(chart: ChartOfAccounts(ledgerID: id, accounts: accounts), baseCurrency: .usd)
            return try Self(id: id, url: url, repo: repo, cash: accounts[0].id, asset: accounts[1].id, income: accounts[2].id,
                            expense: accounts[3].id, liability: accounts[4].id,
                            jan: AccountingDate(year: 2026, month: 1, day: 31), feb: AccountingDate(year: 2026, month: 2, day: 28))
        }
    }
}
