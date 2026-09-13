import FinancialCore
import LedgerDomain
import Testing

struct InMemoryLedgerTests {
    @Test func appliesAnEntryAndPublishesDebitPositiveBalancesAndRevision() async throws {
        let fixture = try Fixture(currency: .twd)
        let ledger = fixture.ledger()
        let entry = try fixture.entry([
            fixture.posting(fixture.expense, .debit, 250),
            fixture.posting(fixture.expense, .debit, 75),
            fixture.posting(fixture.cash, .credit, 325),
        ])

        let result = try await ledger.apply(entry)
        let snapshot = await ledger.snapshot()

        #expect(result.entry == entry)
        #expect(result.revision == 1)
        #expect(snapshot.entries == [entry])
        #expect(snapshot.revision == 1)
        #expect(snapshot.debitPositiveBalances == [
            fixture.expense: Money(minorUnits: 325, currency: .twd),
            fixture.cash: Money(minorUnits: -325, currency: .twd),
        ])
        #expect(try await ledger.debitPositiveBalance(for: fixture.equity) == Money(minorUnits: 0, currency: .twd))
    }

    @Test func identicalRetryReturnsTheOriginalResultAfterAnotherCommit() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let entry = try fixture.transfer(100)
        let original = try await ledger.apply(entry)
        _ = try await ledger.apply(fixture.transfer(25))
        let before = await ledger.snapshot()
        let reconstructed = try fixture.entry(entry.postings, id: entry.id, operationID: entry.operationID)

        #expect(try await ledger.apply(reconstructed) == original)
        #expect(await ledger.snapshot() == before)
        #expect(before.revision == 2)
        #expect(before.debitPositiveBalances[fixture.cash]?.minorUnits == 125)
    }

    @Test func concurrentIdenticalRetriesCommitOnlyOnce() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let entry = try fixture.transfer(250)
        let results = try await withThrowingTaskGroup(of: LedgerApplicationResult.self) { group in
            for _ in 0..<12 {
                group.addTask { try await ledger.apply(entry) }
            }
            var results: [LedgerApplicationResult] = []
            for try await result in group {
                results.append(result)
            }
            return results
        }

        #expect(results.count == 12)
        #expect(results.allSatisfy { $0.entry == entry && $0.revision == 1 })
        let snapshot = await ledger.snapshot()
        #expect(snapshot.entries == [entry])
        #expect(snapshot.revision == 1)
        #expect(snapshot.debitPositiveBalances[fixture.cash]?.minorUnits == 250)
    }

    @Test func rejectsChangedContentWithTheSameOperationID() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let entry = try fixture.transfer(100)
        let original = try await ledger.apply(entry)
        let before = await ledger.snapshot()
        let changed = try fixture.entry(entry.postings, id: entry.id, operationID: entry.operationID, memo: "Changed")

        await #expect(throws: InMemoryLedgerError.operationConflict(entry.operationID)) {
            try await ledger.apply(changed)
        }
        #expect(await ledger.snapshot() == before)
        #expect(try await ledger.apply(entry) == original)
    }

    @Test func rejectsARepeatedEntryIDUnderANewOperation() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let entry = try fixture.transfer(100)
        _ = try await ledger.apply(entry)
        let before = await ledger.snapshot()
        let repeated = try fixture.entry(try fixture.transfer(50).postings, id: entry.id)

        await #expect(throws: InMemoryLedgerError.duplicateEntry(entry.id)) {
            try await ledger.apply(repeated)
        }
        #expect(await ledger.snapshot() == before)
    }

    @Test func rejectsAPostingIdentityReusedInAnotherEntry() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let debit = try fixture.posting(fixture.cash, .debit, 100)
        let first = try fixture.entry([debit, fixture.posting(fixture.equity, .credit, 100)])
        let second = try fixture.entry([debit, fixture.posting(fixture.expense, .credit, 100)])
        _ = try await ledger.apply(first)
        let before = await ledger.snapshot()

        await #expect(throws: InMemoryLedgerError.duplicatePosting(debit.id)) {
            try await ledger.apply(second)
        }
        #expect(await ledger.snapshot() == before)
    }

    @Test func rejectsAnEntryFromAnotherLedger() async throws {
        let fixture = try Fixture()
        let other = try Fixture()
        let ledger = fixture.ledger()
        let entry = try other.transfer(100)
        let before = await ledger.snapshot()

        await #expect(throws: InMemoryLedgerError.ledgerMismatch(expected: fixture.ledgerID, actual: other.ledgerID)) {
            try await ledger.apply(entry)
        }
        #expect(await ledger.snapshot() == before)
    }

    @Test func rejectsAnEntryInTheWrongCurrency() async throws {
        let fixture = try Fixture()
        let ledger = InMemoryLedger(chart: fixture.chart, baseCurrency: .twd)
        let entry = try fixture.transfer(100)
        let before = await ledger.snapshot()

        await #expect(throws: InMemoryLedgerError.baseCurrencyMismatch(expected: .twd, actual: .usd)) {
            try await ledger.apply(entry)
        }
        #expect(await ledger.snapshot() == before)
    }

    @Test func missingAccountAfterAValidLineLeavesTheWholeLedgerUnchanged() async throws {
        let fixture = try Fixture()
        let current = try ChartOfAccounts(ledgerID: fixture.ledgerID, accounts: [
            fixture.account(fixture.cash, type: .asset), fixture.account(fixture.equity, type: .equity),
        ])
        let ledger = InMemoryLedger(chart: current, baseCurrency: .usd)
        _ = try await ledger.apply(fixture.transfer(100))
        let entry = try fixture.entry([
            fixture.posting(fixture.cash, .credit, 25), fixture.posting(fixture.expense, .debit, 25),
        ])
        let before = await ledger.snapshot()

        await #expect(throws: AccountValidationError.accountNotFound(fixture.expense)) {
            try await ledger.apply(entry)
        }
        #expect(await ledger.snapshot() == before)
        #expect(try await ledger.debitPositiveBalance(for: fixture.cash).minorUnits == 100)
    }

    @Test func rejectsAnAccountThatIsAGroupInTheLedgerChart() async throws {
        let fixture = try Fixture()
        let current = try ChartOfAccounts(ledgerID: fixture.ledgerID, accounts: [
            fixture.account(fixture.cash, type: .asset, role: .group),
            fixture.account(fixture.equity, type: .equity),
        ])
        let ledger = InMemoryLedger(chart: current, baseCurrency: .usd)
        let entry = try fixture.transfer(100)
        let before = await ledger.snapshot()

        await #expect(throws: AccountValidationError.groupAccountCannotReceivePostings(fixture.cash)) {
            try await ledger.apply(entry)
        }
        #expect(await ledger.snapshot() == before)
    }

    @Test func overflowRollsBackAndTheSameOperationCanSucceedOnRetry() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        _ = try await ledger.apply(fixture.transfer(.max))
        let entry = try fixture.entry([
            fixture.posting(fixture.expense, .credit, 1), fixture.posting(fixture.cash, .debit, 1),
        ])
        let before = await ledger.snapshot()

        await #expect(throws: InMemoryLedgerError.balanceOverflow(fixture.cash)) {
            try await ledger.apply(entry)
        }
        #expect(await ledger.snapshot() == before)
        #expect(try await ledger.debitPositiveBalance(for: fixture.expense).minorUnits == 0)

        _ = try await ledger.apply(fixture.entry([
            fixture.posting(fixture.cash, .credit, 1), fixture.posting(fixture.equity, .debit, 1),
        ]))
        let retried = try await ledger.apply(entry)
        #expect(retried.revision == 3)
        #expect(try await ledger.debitPositiveBalance(for: fixture.cash).minorUnits == .max)
        #expect(try await ledger.debitPositiveBalance(for: fixture.expense).minorUnits == -1)
        #expect((await ledger.snapshot()).entries.last == entry)
    }

    @Test func rejectsABalanceBelowTheMinimumMinorUnits() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        _ = try await ledger.apply(fixture.transfer(.max))
        _ = try await ledger.apply(fixture.entry([
            fixture.posting(fixture.expense, .debit, 1), fixture.posting(fixture.equity, .credit, 1),
        ]))
        let before = await ledger.snapshot()
        let belowMinimum = try fixture.entry([
            fixture.posting(fixture.expense, .debit, 1), fixture.posting(fixture.equity, .credit, 1),
        ])

        #expect(try await ledger.debitPositiveBalance(for: fixture.equity).minorUnits == .min)
        await #expect(throws: InMemoryLedgerError.balanceOverflow(fixture.equity)) {
            try await ledger.apply(belowMinimum)
        }
        #expect(await ledger.snapshot() == before)
    }

    @Test func validatesFinalBalancesWithoutApplyingIntermediateLineBalances() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        _ = try await ledger.apply(fixture.transfer(.max))
        let entry = try fixture.entry([
            fixture.posting(fixture.cash, .debit, 1),
            fixture.posting(fixture.cash, .credit, 1),
            fixture.posting(fixture.equity, .debit, 3),
            fixture.posting(fixture.expense, .credit, 3),
        ])

        #expect(try await ledger.apply(entry).revision == 2)
        #expect(try await ledger.debitPositiveBalance(for: fixture.cash).minorUnits == .max)
        #expect(try await ledger.debitPositiveBalance(for: fixture.expense).minorUnits == -3)
    }
}

private struct Fixture {
    let ledgerID: LedgerID
    let currency: Currency
    let cash = AccountID()
    let equity = AccountID()
    let expense = AccountID()
    let chart: ChartOfAccounts

    init(currency: Currency = .usd) throws {
        let ledgerID = LedgerID()
        self.ledgerID = ledgerID
        self.currency = currency
        self.chart = try ChartOfAccounts(ledgerID: ledgerID, accounts: [
            LedgerAccount(id: cash, ledgerID: ledgerID, classification: AccountClassification(type: .asset), role: .posting),
            LedgerAccount(id: equity, ledgerID: ledgerID, classification: AccountClassification(type: .equity), role: .posting),
            LedgerAccount(id: expense, ledgerID: ledgerID, classification: AccountClassification(type: .expense), role: .posting),
        ])
    }

    func account(_ id: AccountID, type: AccountType, role: AccountRole = .posting) -> LedgerAccount {
        LedgerAccount(id: id, ledgerID: ledgerID, classification: AccountClassification(type: type), role: role)
    }

    func ledger() -> InMemoryLedger {
        InMemoryLedger(chart: chart, baseCurrency: currency)
    }

    func posting(_ accountID: AccountID, _ side: PostingSide, _ units: Int64) throws -> Posting {
        let amount = Money(minorUnits: units, currency: currency)
        return try Posting(
            id: PostingID(), ledgerID: ledgerID, accountID: accountID, side: side,
            originalAmount: amount, baseAmount: amount, ledgerCurrency: currency, chart: chart
        )
    }

    func transfer(_ units: Int64) throws -> JournalEntry {
        try entry([posting(cash, .debit, units), posting(equity, .credit, units)])
    }

    func entry(
        _ postings: [Posting], id: JournalEntryID = JournalEntryID(),
        operationID: OperationID = OperationID(), memo: String = ""
    ) throws -> JournalEntry {
        try JournalEntry(
            id: id, operationID: operationID, ledgerID: ledgerID,
            effectiveDate: AccountingDate(key: 20_241_231), baseCurrency: currency,
            memo: memo, postings: postings, chart: chart
        )
    }
}
