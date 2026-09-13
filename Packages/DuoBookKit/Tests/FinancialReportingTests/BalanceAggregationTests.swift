import FinancialCore
import FinancialReporting
import LedgerDomain
import Testing

struct BalanceAggregationTests {
    @Test func rollsEachDescendantOnceAndKeepsPostingParentsOwnBalanceSeparate() async throws {
        let ledgerID = LedgerID()
        let root = account(in: ledgerID, .asset, role: .group)
        let cash = account(in: ledgerID, .asset, role: .group, parent: root.id)
        let bank = account(in: ledgerID, .asset, parent: cash.id)
        let wallet = account(in: ledgerID, .asset, parent: cash.id)
        let reserve = account(in: ledgerID, .asset, parent: bank.id)
        let property = account(in: ledgerID, .asset, parent: root.id)
        let income = account(in: ledgerID, .income)
        let empty = account(in: ledgerID, .asset, role: .group, parent: root.id)
        let fixture = try Fixture(ledgerID, [reserve, empty, income, bank, property, wallet, root, cash])
        let ledger = fixture.ledger()
        _ = try await ledger.apply(fixture.entry([
            (bank.id, .debit, 500), (bank.id, .debit, 200), (wallet.id, .debit, 100),
            (reserve.id, .debit, 200), (property.id, .debit, 300), (income.id, .credit, 1_300),
        ]))

        let result = try await fixture.aggregate(ledger)
        #expect(result.revision == 1)
        #expect(result.directDebitPositiveBalances[bank.id]?.minorUnits == 700)
        #expect(result.directDebitPositiveBalances[cash.id] == nil)
        #expect(result.debitPositiveBalances[bank.id]?.minorUnits == 900)
        #expect(result.debitPositiveBalances[cash.id]?.minorUnits == 1_000)
        #expect(result.debitPositiveBalances[root.id]?.minorUnits == 1_300)
        #expect(result.debitPositiveBalances[empty.id]?.minorUnits == 0)
        #expect(result.typeTotals[.asset]?.minorUnits == 1_300)
        #expect(result.typeTotals[.income]?.minorUnits == 1_300)
    }

    @Test func displaysContraBalancesOnTheirOwnSideAndReducesParentAndTypeTotals() async throws {
        let ledgerID = LedgerID()
        let assets = account(in: ledgerID, .asset, role: .group)
        let property = account(in: ledgerID, .asset, parent: assets.id)
        let depreciation = account(in: ledgerID, .asset, parent: assets.id, normalSide: .credit)
        let debts = account(in: ledgerID, .liability, role: .group)
        let loan = account(in: ledgerID, .liability, parent: debts.id)
        let expense = account(in: ledgerID, .expense)
        let equity = account(in: ledgerID, .equity)
        let fixture = try Fixture(ledgerID, [loan, depreciation, assets, property, debts, expense, equity])
        let ledger = fixture.ledger()
        _ = try await ledger.apply(fixture.entry([
            (property.id, .debit, 1_000), (expense.id, .debit, 200), (depreciation.id, .credit, 200),
            (loan.id, .credit, 300), (equity.id, .credit, 700),
        ]))

        let result = try await fixture.aggregate(ledger)
        #expect(result.debitPositiveBalances[depreciation.id]?.minorUnits == -200)
        #expect(result.normalBalances[depreciation.id]?.minorUnits == 200)
        #expect(result.normalBalances[assets.id]?.minorUnits == 800)
        #expect(result.normalBalances[debts.id]?.minorUnits == 300)
        #expect(result.typeTotals[.asset]?.minorUnits == 800)
        #expect(result.typeTotals[.liability]?.minorUnits == 300)
        #expect(result.typeTotals[.expense]?.minorUnits == 200)
    }

    @Test func mixedHierarchyRollsUpSignedBalancesWithoutReclassifyingAccountTypes() async throws {
        let ledgerID = LedgerID()
        let group = account(in: ledgerID, .asset, role: .group)
        let asset = account(in: ledgerID, .asset, parent: group.id)
        let debt = account(in: ledgerID, .liability, parent: group.id)
        let equity = account(in: ledgerID, .equity)
        let fixture = try Fixture(ledgerID, [debt, equity, group, asset])
        let ledger = fixture.ledger()
        _ = try await ledger.apply(fixture.entry([
            (asset.id, .debit, 800), (debt.id, .credit, 200), (equity.id, .credit, 600),
        ]))

        let result = try await fixture.aggregate(ledger)
        #expect(result.debitPositiveBalances[group.id]?.minorUnits == 600)
        #expect(result.typeTotals[.asset]?.minorUnits == 800)
        #expect(result.typeTotals[.liability]?.minorUnits == 200)
        #expect(result.typeTotals[.equity]?.minorUnits == 600)
    }

    @Test func includesOpeningSameDayActivityAndEffectiveCorrectionsAtTheInclusiveCutoff() async throws {
        let ledgerID = LedgerID()
        let cash = account(in: ledgerID, .asset)
        let equity = account(in: ledgerID, .equity)
        let expense = account(in: ledgerID, .expense)
        let fixture = try Fixture(ledgerID, [cash, equity, expense], currency: .twd)
        let ledger = fixture.ledger()
        let yesterday = try AccountingDate(key: 20_241_231)
        let next = try AccountingDate(key: 20_250_102)
        let future = try AccountingDate(key: 20_250_103)
        _ = try await ledger.applyOpeningPositions(OpeningPositions(
            id: JournalEntryID(), operationID: OperationID(), effectiveDate: fixture.day,
            positions: [OpeningPosition(postingID: PostingID(), accountID: cash.id, amount: Money(minorUnits: 1_000, currency: .twd))],
            equityAccountID: equity.id, equityPostingID: PostingID()
        ))
        _ = try await ledger.apply(fixture.entry([(expense.id, .debit, 50), (cash.id, .credit, 50)], date: future))
        let original = try fixture.entry([(expense.id, .debit, 200), (cash.id, .credit, 200)])
        _ = try await ledger.apply(original)
        _ = try await ledger.applyCorrection(JournalCorrection(
            originalEntryID: original.id, reversalEntryID: JournalEntryID(), operationID: OperationID(),
            effectiveDate: next, reversalPostingIDs: [PostingID(), PostingID()]
        ))

        let before = try await fixture.aggregate(ledger, through: yesterday)
        let sameDay = try await fixture.aggregate(ledger, through: fixture.day)
        let afterUndo = try await fixture.aggregate(ledger, through: next)
        let all = try await fixture.aggregate(ledger)
        #expect(before.normalBalances[cash.id]?.minorUnits == 0)
        #expect(sameDay.through == fixture.day)
        #expect(sameDay.normalBalances[cash.id] == Money(minorUnits: 800, currency: .twd))
        #expect(sameDay.typeTotals[.expense]?.minorUnits == 200)
        #expect(afterUndo.normalBalances[cash.id]?.minorUnits == 1_000)
        #expect(afterUndo.typeTotals[.expense]?.minorUnits == 0)
        #expect(all.normalBalances[cash.id]?.minorUnits == 950)
        #expect(all.typeTotals[.income]?.minorUnits == 0)
    }

    @Test func emptyHistoryHasZeroPostingGroupAndTypeBalances() async throws {
        let ledgerID = LedgerID()
        let group = account(in: ledgerID, .expense, role: .group)
        let child = account(in: ledgerID, .expense, parent: group.id)
        let fixture = try Fixture(ledgerID, [child, group])
        let result = try await fixture.aggregate(fixture.ledger())
        let zero = Money(minorUnits: 0, currency: .usd)

        #expect(result.directDebitPositiveBalances == [child.id: zero])
        #expect(result.normalBalances == [group.id: zero, child.id: zero])
        #expect(result.typeTotals.count == 5)
        #expect(result.typeTotals.values.allSatisfy { $0 == zero })
    }

    @Test func rollsUpADeepTreeWithoutRepeatingLeafContributions() async throws {
        let ledgerID = LedgerID()
        let root = account(in: ledgerID, .asset, role: .group)
        var ancestors = [root]
        for _ in 0..<900 {
            ancestors.append(account(in: ledgerID, .asset, role: .group, parent: ancestors.last?.id))
        }
        let leaf = account(in: ledgerID, .asset, parent: ancestors.last?.id)
        let equity = account(in: ledgerID, .equity)
        let fixture = try Fixture(ledgerID, Array(([equity] + ancestors + [leaf]).reversed()))
        let ledger = fixture.ledger()
        _ = try await ledger.apply(fixture.entry([(leaf.id, .debit, 42), (equity.id, .credit, 42)]))

        let result = try await fixture.aggregate(ledger)
        #expect(ancestors.allSatisfy { result.debitPositiveBalances[$0.id]?.minorUnits == 42 })
        #expect(result.typeTotals[.asset]?.minorUnits == 42)
    }

    @Test func checkedReplayAcceptsAtomicEditsWhoseIntermediatePostingBalanceWouldOverflow() async throws {
        let ledgerID = LedgerID()
        let cash = account(in: ledgerID, .asset)
        let equity = account(in: ledgerID, .equity)
        let reserve = account(in: ledgerID, .liability)
        let expense = account(in: ledgerID, .expense)
        let fixture = try Fixture(ledgerID, [cash, equity, reserve, expense])
        let ledger = fixture.ledger()
        let original = try fixture.entry([(expense.id, .debit, 10), (cash.id, .credit, 10)])
        _ = try await ledger.apply(original)
        _ = try await ledger.apply(fixture.entry([(cash.id, .debit, .max), (equity.id, .credit, .max)]))
        _ = try await ledger.apply(fixture.entry([(cash.id, .debit, 10), (reserve.id, .credit, 10)]))
        let operation = OperationID()
        let edit = try fixture.entry([(expense.id, .debit, 15), (cash.id, .credit, 15)], operationID: operation)
        _ = try await ledger.applyCorrection(JournalCorrection(
            originalEntryID: original.id, reversalEntryID: JournalEntryID(), operationID: operation,
            effectiveDate: fixture.day, reversalPostingIDs: [PostingID(), PostingID()], replacement: edit
        ))
        let result = try await fixture.aggregate(ledger)
        #expect(result.normalBalances[cash.id]?.minorUnits == Int64.max - 5)
        #expect(result.normalBalances[expense.id]?.minorUnits == 15)
    }

    @Test func offsettingChildrenKeepARepresentableRollupAtTheMinorUnitLimit() async throws {
        let ledgerID = LedgerID()
        let group = account(in: ledgerID, .asset, role: .group)
        let first = account(in: ledgerID, .asset, parent: group.id)
        let second = account(in: ledgerID, .asset, parent: group.id)
        let contra = account(in: ledgerID, .asset, parent: group.id, normalSide: .credit)
        let equity = account(in: ledgerID, .equity)
        let debt = account(in: ledgerID, .liability)
        let fixture = try Fixture(ledgerID, [group, contra, first, second, equity, debt])
        let ledger = fixture.ledger()
        _ = try await ledger.apply(fixture.entry([(first.id, .debit, .max), (equity.id, .credit, .max)]))
        _ = try await ledger.apply(fixture.entry([(second.id, .debit, .max), (debt.id, .credit, .max)]))
        _ = try await ledger.apply(fixture.entry([(debt.id, .debit, .max), (contra.id, .credit, .max)]))

        let result = try await fixture.aggregate(ledger)
        #expect(result.normalBalances[group.id]?.minorUnits == .max)
        #expect(result.typeTotals[.asset]?.minorUnits == .max)
        #expect(result.typeTotals[.liability]?.minorUnits == 0)
    }

    @Test func rejectsAnUnrepresentableGroupBalance() async throws {
        let ledgerID = LedgerID()
        let parent = account(in: ledgerID, .asset, role: .group)
        let first = account(in: ledgerID, .asset, parent: parent.id)
        let second = account(in: ledgerID, .asset, parent: parent.id)
        let equity = account(in: ledgerID, .equity)
        let debt = account(in: ledgerID, .liability)
        let fixture = try Fixture(ledgerID, [parent, first, second, equity, debt])
        let ledger = fixture.ledger()
        _ = try await ledger.apply(fixture.entry([(first.id, .debit, .max), (equity.id, .credit, .max)]))
        _ = try await ledger.apply(fixture.entry([(second.id, .debit, 1), (debt.id, .credit, 1)]))
        let snapshot = await ledger.snapshot()

        #expect(throws: BalanceAggregationError.accountOverflow(parent.id)) {
            try BalanceAggregation(snapshot: snapshot, chart: fixture.chart)
        }
    }

    @Test func rejectsAnUnrepresentableTypeTotalAcrossRoots() async throws {
        let ledgerID = LedgerID()
        let first = account(in: ledgerID, .asset)
        let second = account(in: ledgerID, .asset)
        let equity = account(in: ledgerID, .equity)
        let debt = account(in: ledgerID, .liability)
        let fixture = try Fixture(ledgerID, [first, second, equity, debt])
        let ledger = fixture.ledger()
        _ = try await ledger.apply(fixture.entry([(first.id, .debit, .max), (equity.id, .credit, .max)]))
        _ = try await ledger.apply(fixture.entry([(second.id, .debit, 1), (debt.id, .credit, 1)]))
        let snapshot = await ledger.snapshot()

        #expect(throws: BalanceAggregationError.typeOverflow(.asset)) {
            try BalanceAggregation(snapshot: snapshot, chart: fixture.chart)
        }
    }

    @Test func rejectsAChartFromAnotherLedger() async throws {
        let fixture = try Fixture(LedgerID(), [])
        let other = try Fixture(LedgerID(), [])
        let snapshot = await fixture.ledger().snapshot()
        #expect(throws: BalanceAggregationError.ledgerMismatch(expected: fixture.ledgerID, actual: other.ledgerID)) {
            try BalanceAggregation(snapshot: snapshot, chart: other.chart)
        }
    }

    private func account(
        in ledger: LedgerID, _ type: AccountType, role: AccountRole = .posting,
        parent: AccountID? = nil, normalSide: PostingSide? = nil
    ) -> LedgerAccount {
        LedgerAccount(
            id: AccountID(), ledgerID: ledger, classification: AccountClassification(type: type, normalSide: normalSide),
            role: role, parentID: parent
        )
    }
}

private struct Fixture {
    let ledgerID: LedgerID
    let chart: ChartOfAccounts
    let currency: Currency
    let day: AccountingDate

    init(_ ledgerID: LedgerID, _ accounts: [LedgerAccount], currency: Currency = .usd) throws {
        self.ledgerID = ledgerID
        self.chart = try ChartOfAccounts(ledgerID: ledgerID, accounts: accounts)
        self.currency = currency
        self.day = try AccountingDate(key: 20_250_101)
    }

    func ledger() -> InMemoryLedger {
        InMemoryLedger(chart: chart, baseCurrency: currency)
    }

    func entry(
        _ lines: [(AccountID, PostingSide, Int64)], date: AccountingDate? = nil, operationID: OperationID = OperationID()
    ) throws -> JournalEntry {
        let postings = try lines.map { accountID, side, units in
            let amount = Money(minorUnits: units, currency: currency)
            return try Posting(
                id: PostingID(), ledgerID: ledgerID, accountID: accountID, side: side,
                originalAmount: amount, baseAmount: amount, ledgerCurrency: currency, chart: chart
            )
        }
        return try JournalEntry(
            id: JournalEntryID(), operationID: operationID, ledgerID: ledgerID,
            effectiveDate: date ?? day, baseCurrency: currency, postings: postings, chart: chart
        )
    }

    func aggregate(_ ledger: InMemoryLedger, through: AccountingDate? = nil) async throws -> BalanceAggregation {
        try BalanceAggregation(snapshot: await ledger.snapshot(), chart: chart, through: through)
    }
}
