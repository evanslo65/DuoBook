import FinancialCore
import LedgerDomain
import Testing

struct JournalEntryTests {
    @Test(arguments: [Currency.usd, .twd])
    func acceptsABalancedEntryAndPreservesItsMetadataAndOrder(currency: Currency) throws {
        let fixture = try Fixture(currency: currency)
        let id = JournalEntryID()
        let operationID = OperationID()
        let date = try AccountingDate(key: 20_241_231)
        let credit = try fixture.posting(fixture.cash.id, .credit, 625)
        let debit = try fixture.posting(fixture.expense.id, .debit, 625)

        let entry = try JournalEntry(
            id: id, operationID: operationID, ledgerID: fixture.ledgerID,
            effectiveDate: date, baseCurrency: currency, memo: "Groceries",
            postings: [credit, debit], chart: fixture.chart
        )

        #expect(entry.id == id)
        #expect(entry.operationID == operationID)
        #expect(entry.ledgerID == fixture.ledgerID)
        #expect(entry.effectiveDate == date)
        #expect(entry.baseCurrency == currency)
        #expect(entry.memo == "Groceries")
        #expect(entry.postings == [credit, debit])
        #expect(entry.totalPerSide == Money(minorUnits: 625, currency: currency))
    }

    @Test func acceptsSplitLinesUsingTheSameAccountWhenAnotherAccountIsPresent() throws {
        let fixture = try Fixture()
        let first = try fixture.posting(fixture.expense.id, .debit, 300)
        let second = try fixture.posting(fixture.expense.id, .debit, 200)
        let credit = try fixture.posting(fixture.cash.id, .credit, 500)

        let entry = try fixture.entry([first, credit, second])

        #expect(entry.postings == [first, credit, second])
        #expect(entry.totalPerSide == Money(minorUnits: 500, currency: .usd))
    }

    @Test(arguments: [Int64(99), 101])
    func rejectsAnImbalanceOfOneMinorUnit(creditUnits: Int64) throws {
        let fixture = try Fixture()
        let debit = try fixture.posting(fixture.expense.id, .debit, 100)
        let credit = try fixture.posting(fixture.cash.id, .credit, creditUnits)

        #expect(throws: JournalEntryValidationError.unbalanced(debitMinorUnits: 100, creditMinorUnits: creditUnits)) {
            try fixture.entry([debit, credit])
        }
    }

    @Test(arguments: [(PostingSide.debit, Int64(200), Int64(0)), (.credit, 0, 200)])
    func rejectsTwoAccountsOnOnlyOneSide(side: PostingSide, debits: Int64, credits: Int64) throws {
        let fixture = try Fixture()
        let first = try fixture.posting(fixture.expense.id, side, 100)
        let second = try fixture.posting(fixture.cash.id, side, 100)

        #expect(throws: JournalEntryValidationError.unbalanced(debitMinorUnits: debits, creditMinorUnits: credits)) {
            try fixture.entry([first, second])
        }
    }

    @Test(arguments: [0, 1])
    func rejectsEmptyAndSingleLineEntries(lineCount: Int) throws {
        let fixture = try Fixture()
        let debit = try fixture.posting(fixture.expense.id, .debit, 100)

        #expect(throws: JournalEntryValidationError.tooFewDistinctAccounts) {
            try fixture.entry(Array([debit].prefix(lineCount)))
        }
    }

    @Test func rejectsBalancedDebitsAndCreditsOnOneAccount() throws {
        let fixture = try Fixture()
        let debit = try fixture.posting(fixture.cash.id, .debit, 100)
        let credit = try fixture.posting(fixture.cash.id, .credit, 100)

        #expect(throws: JournalEntryValidationError.tooFewDistinctAccounts) {
            try fixture.entry([debit, credit])
        }
    }

    @Test func acceptsTheMaximumRepresentableTotalPerSide() throws {
        let fixture = try Fixture()
        let first = try fixture.posting(fixture.expense.id, .debit, .max - 1)
        let second = try fixture.posting(fixture.expense.id, .debit, 1)
        let credit = try fixture.posting(fixture.cash.id, .credit, .max)

        #expect(try fixture.entry([first, credit, second]).totalPerSide == Money(minorUnits: .max, currency: .usd))
    }

    @Test(arguments: [PostingSide.debit, .credit])
    func rejectsOverflowEvenWhenBothSidesWouldHaveTheSameTotal(side: PostingSide) throws {
        let fixture = try Fixture()
        let first = try fixture.posting(fixture.expense.id, side, .max)
        let second = try fixture.posting(fixture.expense.id, side, 1)
        let third = try fixture.posting(fixture.cash.id, side.opposite, .max)
        let fourth = try fixture.posting(fixture.cash.id, side.opposite, 1)

        #expect(throws: JournalEntryValidationError.totalOverflow(side: side)) {
            try fixture.entry([first, second, third, fourth])
        }
    }

    @Test func rejectsASecondPostingWithTheSameIdentity() throws {
        let fixture = try Fixture()
        let debit = try fixture.posting(fixture.expense.id, .debit, 100)
        let credit = try fixture.posting(fixture.cash.id, .credit, 200)

        #expect(throws: JournalEntryValidationError.duplicatePosting(debit.id)) {
            try fixture.entry([debit, credit, debit])
        }
    }

    @Test func rejectsAPostingFromAnotherLedger() throws {
        let fixture = try Fixture()
        let elsewhere = try Fixture()
        let debit = try fixture.posting(fixture.expense.id, .debit, 100)
        let credit = try elsewhere.posting(elsewhere.cash.id, .credit, 100)

        #expect(throws: JournalEntryValidationError.postingLedgerMismatch(
            postingID: credit.id, expected: fixture.ledgerID, actual: elsewhere.ledgerID
        )) {
            try fixture.entry([debit, credit])
        }
    }

    @Test func rejectsAPostingInTheWrongCurrencyEvenWhenMinorUnitsMatch() throws {
        let fixture = try Fixture()
        let debit = try fixture.posting(fixture.expense.id, .debit, 100)
        let credit = try fixture.posting(fixture.cash.id, .credit, 100, currency: .twd)

        #expect(throws: JournalEntryValidationError.postingCurrencyMismatch(
            postingID: credit.id, expected: .usd, actual: .twd
        )) {
            try fixture.entry([debit, credit])
        }
    }

    @Test func rechecksAccountEligibilityAgainstTheEntryChart() throws {
        let fixture = try Fixture()
        let debit = try fixture.posting(fixture.expense.id, .debit, 100)
        let credit = try fixture.posting(fixture.cash.id, .credit, 100)
        let group = LedgerAccount(
            id: fixture.cash.id, ledgerID: fixture.ledgerID, classification: fixture.cash.classification, role: .group
        )
        let current = try ChartOfAccounts(ledgerID: fixture.ledgerID, accounts: [fixture.expense, group])

        #expect(throws: AccountValidationError.groupAccountCannotReceivePostings(group.id)) {
            try fixture.entry([debit, credit], chart: current)
        }
    }
}

private struct Fixture {
    let ledgerID: LedgerID
    let currency: Currency
    let cash: LedgerAccount
    let expense: LedgerAccount
    let chart: ChartOfAccounts

    init(currency: Currency = .usd) throws {
        let ledgerID = LedgerID()
        let cash = LedgerAccount(
            id: AccountID(), ledgerID: ledgerID, classification: AccountClassification(type: .asset), role: .posting
        )
        let expense = LedgerAccount(
            id: AccountID(), ledgerID: ledgerID, classification: AccountClassification(type: .expense), role: .posting
        )
        self.ledgerID = ledgerID
        self.currency = currency
        self.cash = cash
        self.expense = expense
        self.chart = try ChartOfAccounts(ledgerID: ledgerID, accounts: [cash, expense])
    }

    func posting(_ accountID: AccountID, _ side: PostingSide, _ units: Int64, currency: Currency? = nil) throws -> Posting {
        let currency = currency ?? self.currency
        let amount = Money(minorUnits: units, currency: currency)
        return try Posting(
            id: PostingID(), ledgerID: ledgerID, accountID: accountID, side: side,
            originalAmount: amount, baseAmount: amount, ledgerCurrency: currency, chart: chart
        )
    }

    func entry(_ postings: [Posting], chart: ChartOfAccounts? = nil) throws -> JournalEntry {
        try JournalEntry(
            id: JournalEntryID(), operationID: OperationID(), ledgerID: ledgerID,
            effectiveDate: AccountingDate(key: 20_241_231), baseCurrency: currency,
            postings: postings, chart: chart ?? self.chart
        )
    }
}
