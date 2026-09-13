import FinancialCore
import LedgerDomain
import Testing

struct LedgerIntegrityTests {
    @Test func healthyOpeningAndEditedLedgerPassesWithoutChangingStateOrRetryResults() async throws {
        let fixture = try Fixture()
        let ledger = InMemoryLedger(chart: fixture.chart, baseCurrency: .usd)
        let initial = OpeningPositions(
            id: JournalEntryID(), operationID: OperationID(), effectiveDate: fixture.day,
            positions: [OpeningPosition(postingID: PostingID(), accountID: fixture.cash.id, amount: fixture.money(1_000))],
            equityAccountID: fixture.equity.id, equityPostingID: PostingID()
        )
        _ = try await ledger.applyOpeningPositions(initial)
        let original = try fixture.expense(100)
        _ = try await ledger.apply(original)
        let operation = OperationID()
        let replacement = try fixture.expense(160, operation: operation)
        let edit = JournalCorrection(
            originalEntryID: original.id, reversalEntryID: JournalEntryID(), operationID: operation,
            effectiveDate: fixture.day, reversalPostingIDs: [PostingID(), PostingID()], replacement: replacement
        )
        let receipt = try await ledger.applyCorrection(edit)
        let before = await ledger.snapshot()

        try await ledger.checkIntegrity()
        #expect(await ledger.snapshot() == before)
        #expect(try await ledger.applyCorrection(edit) == receipt)
        #expect(await ledger.snapshot() == before)
    }

    @Test func emptyLedgerPassesIntegrityChecks() async throws {
        let fixture = try Fixture()
        let ledger = InMemoryLedger(chart: fixture.chart, baseCurrency: .usd)
        try await ledger.checkIntegrity()
        #expect((await ledger.snapshot()).revision == 0)
    }

    @Test func rejectsDanglingAccountsAndHierarchyCycles() throws {
        let fixture = try Fixture()
        let missingParent = AccountID()
        let orphan = fixture.account(parent: missingParent)
        let cycleID = AccountID()
        let cycle = fixture.account(id: cycleID, parent: cycleID)
        let entry = fixture.header()
        let orphanRecords = fixture.records(entries: [entry], accounts: [orphan])
        let cyclicRecords = fixture.records(entries: [entry], accounts: [cycle])

        #expect(throws: AccountValidationError.missingParent(accountID: orphan.id, parentID: missingParent)) {
            try LedgerIntegrity.check(orphanRecords)
        }
        #expect(throws: AccountValidationError.hierarchyCycle(cycleID)) {
            try LedgerIntegrity.check(cyclicRecords)
        }
    }

    @Test func rejectsDuplicateEntriesAndPostingIdentitiesAcrossEntries() throws {
        let fixture = try Fixture()
        let first = fixture.header()
        let second = fixture.header()
        let repeated = fixture.line(first, .debit, fixture.expenseAccount.id, 100)
        let duplicateLine = fixture.line(second, .credit, fixture.cash.id, 100, id: repeated.id)

        #expect(throws: LedgerIntegrityError.duplicateEntry(first.id)) {
            try LedgerIntegrity.check(fixture.records(entries: [first, first]))
        }
        #expect(throws: LedgerIntegrityError.duplicatePosting(repeated.id)) {
            try LedgerIntegrity.check(fixture.records(entries: [first, second], lines: [repeated, duplicateLine]))
        }
    }

    @Test func rejectsOrphanLinesAndMissingPostingAccounts() throws {
        let fixture = try Fixture()
        let entry = fixture.header()
        let line = fixture.line(entry, .debit, fixture.expenseAccount.id, 100)
        let missing = AccountID()
        let noAccount = fixture.line(entry, .debit, missing, 100)

        #expect(throws: LedgerIntegrityError.orphanPosting(postingID: line.id, entryID: entry.id)) {
            try LedgerIntegrity.check(fixture.records(lines: [line]))
        }
        #expect(throws: AccountValidationError.accountNotFound(missing)) {
            try LedgerIntegrity.check(fixture.records(entries: [entry], lines: [noAccount]))
        }
    }

    @Test func rejectsMalformedSidesNonpositiveAmountsAndMixedCurrency() throws {
        let fixture = try Fixture()
        let entry = fixture.header()
        let invalidSide = fixture.line(entry, .debit, fixture.expenseAccount.id, 100, rawSide: "unknown")
        let zero = fixture.line(entry, .debit, fixture.expenseAccount.id, 0)
        let foreign = fixture.line(entry, .debit, fixture.expenseAccount.id, 100, currency: .twd)

        for (line, error) in [
            (invalidSide, PostingValidationError.invalidSide("unknown")),
            (zero, .nonpositiveOriginalAmount),
            (foreign, .originalCurrencyMismatch(expected: .usd, actual: .twd)),
        ] {
            #expect(throws: LedgerIntegrityError.invalidPosting(line.id, error)) {
                try LedgerIntegrity.check(fixture.records(entries: [entry], lines: [line]))
            }
        }
    }

    @Test func rejectsUnbalancedAndSingleAccountRecords() throws {
        let fixture = try Fixture()
        let entry = fixture.header()
        let debit = fixture.line(entry, .debit, fixture.expenseAccount.id, 200)
        let shortCredit = fixture.line(entry, .credit, fixture.cash.id, 199)
        let sameAccount = fixture.line(entry, .credit, fixture.expenseAccount.id, 200)

        #expect(throws: LedgerIntegrityError.invalidEntry(entry.id, .unbalanced(debitMinorUnits: 200, creditMinorUnits: 199))) {
            try LedgerIntegrity.check(fixture.records(entries: [entry], lines: [debit, shortCredit]))
        }
        #expect(throws: LedgerIntegrityError.invalidEntry(entry.id, .tooFewDistinctAccounts)) {
            try LedgerIntegrity.check(fixture.records(entries: [entry], lines: [debit, sameAccount]))
        }
    }

    @Test func rejectsForeignEntryAndPostingLedgerIDs() throws {
        let fixture = try Fixture()
        let foreign = LedgerID()
        let entry = fixture.header(ledgerID: foreign)
        let local = fixture.header()
        let posting = fixture.line(local, .debit, fixture.expenseAccount.id, 100, ledgerID: foreign)

        #expect(throws: LedgerIntegrityError.entryLedgerMismatch(entry.id)) {
            try LedgerIntegrity.check(fixture.records(entries: [entry]))
        }
        #expect(throws: LedgerIntegrityError.postingLedgerMismatch(posting.id)) {
            try LedgerIntegrity.check(fixture.records(entries: [local], lines: [posting]))
        }
    }

    @Test func rejectsCompetingReversalsAndChangedHistoricalAmounts() throws {
        let fixture = try Fixture()
        let original = fixture.header()
        let originalLines = fixture.expenseLines(original, units: 100)
        let reversal = fixture.header(kind: .reversal(of: original.id))
        let competing = fixture.header(kind: .reversal(of: original.id))

        #expect(throws: LedgerIntegrityError.duplicateReversal(original.id)) {
            try LedgerIntegrity.check(fixture.records(
                entries: [original, reversal, competing],
                lines: originalLines + fixture.reversalLines(reversal, units: 100) + fixture.reversalLines(competing, units: 100)
            ))
        }
        #expect(throws: LedgerIntegrityError.reversalPostingMismatch(reversal.id)) {
            try LedgerIntegrity.check(fixture.records(
                entries: [original, reversal], lines: originalLines + fixture.reversalLines(reversal, units: 101)
            ))
        }
    }

    @Test func rejectsCyclesAndAnUnpairedReplacement() throws {
        let fixture = try Fixture()
        let firstID = JournalEntryID()
        let secondID = JournalEntryID()
        let first = fixture.header(id: firstID, kind: .reversal(of: secondID))
        let second = fixture.header(id: secondID, kind: .reversal(of: firstID))
        let original = fixture.header()
        let replacement = fixture.header(kind: .replacement(of: original.id))

        #expect(throws: LedgerIntegrityError.invalidCorrectionLink(entryID: firstID, originalID: secondID)) {
            try LedgerIntegrity.check(fixture.records(
                entries: [first, second],
                lines: fixture.reversalLines(first, units: 100) + fixture.reversalLines(second, units: 100)
            ))
        }
        #expect(throws: LedgerIntegrityError.invalidCorrectionLink(entryID: replacement.id, originalID: original.id)) {
            try LedgerIntegrity.check(fixture.records(
                entries: [original, replacement],
                lines: fixture.expenseLines(original, units: 100) + fixture.expenseLines(replacement, units: 150)
            ))
        }
    }

    @Test func rejectsRepeatedOperationIDsAndMismatchedRevisions() throws {
        let fixture = try Fixture()
        let first = fixture.header()
        let second = fixture.header(operation: first.operationID)
        let lines = fixture.expenseLines(first, units: 100)

        #expect(throws: LedgerIntegrityError.duplicateOperation(first.operationID)) {
            try LedgerIntegrity.check(fixture.records(
                entries: [first, second], lines: lines + fixture.expenseLines(second, units: 50)
            ))
        }
        #expect(throws: LedgerIntegrityError.revisionMismatch(expected: 1, actual: 5)) {
            try LedgerIntegrity.check(fixture.records(entries: [first], lines: lines, revision: 5))
        }
    }

    @Test func rejectsIncorrectAndMissingCachedBalances() throws {
        let fixture = try Fixture()
        let entry = fixture.header()
        let lines = fixture.expenseLines(entry, units: 100)

        #expect(throws: LedgerIntegrityError.balanceMismatch(
            accountID: fixture.cash.id, expected: fixture.money(-100), actual: fixture.money(-99)
        )) {
            try LedgerIntegrity.check(fixture.records(
                entries: [entry], lines: lines, revision: 1,
                balances: [fixture.cash.id: fixture.money(-99), fixture.expenseAccount.id: fixture.money(100)]
            ))
        }
        #expect(throws: LedgerIntegrityError.balanceMismatch(
            accountID: fixture.expenseAccount.id, expected: fixture.money(100), actual: nil
        )) {
            try LedgerIntegrity.check(fixture.records(
                entries: [entry], lines: lines, revision: 1, balances: [fixture.cash.id: fixture.money(-100)]
            ))
        }
    }

    @Test func rejectsAnOverflowingHistoricalRevisionEvenIfTheFinalCacheMatches() throws {
        let fixture = try Fixture()
        let first = fixture.header()
        let overflow = fixture.header()
        let offsets = fixture.header()
        let lines = [
            fixture.line(first, .debit, fixture.cash.id, .max),
            fixture.line(first, .credit, fixture.equity.id, .max),
            fixture.line(overflow, .debit, fixture.cash.id, 1),
            fixture.line(overflow, .credit, fixture.expenseAccount.id, 1),
            fixture.line(offsets, .credit, fixture.cash.id, 1),
            fixture.line(offsets, .debit, fixture.expenseAccount.id, 1),
        ]

        #expect(throws: LedgerIntegrityError.balanceOverflow(fixture.cash.id)) {
            try LedgerIntegrity.check(fixture.records(
                entries: [first, overflow, offsets], lines: lines, revision: 3,
                balances: [fixture.cash.id: fixture.money(.max), fixture.equity.id: fixture.money(-Int64.max),
                           fixture.expenseAccount.id: fixture.money(0)]
            ))
        }
    }

    @Test func anAtomicCorrectionCanCancelAnOutOfRangeIntermediateBalance() throws {
        let fixture = try Fixture()
        let original = fixture.header()
        let funding = fixture.header()
        let extra = fixture.header()
        let reversal = fixture.header(kind: .reversal(of: original.id))
        let replacement = fixture.header(operation: reversal.operationID, kind: .replacement(of: original.id))
        let lines = fixture.expenseLines(original, units: 10) + [
            fixture.line(funding, .debit, fixture.cash.id, .max),
            fixture.line(funding, .credit, fixture.equity.id, .max),
            fixture.line(extra, .debit, fixture.cash.id, 10),
            fixture.line(extra, .credit, fixture.expenseAccount.id, 10),
        ] + fixture.reversalLines(reversal, units: 10) + fixture.expenseLines(replacement, units: 15)

        try LedgerIntegrity.check(fixture.records(
            entries: [original, funding, extra, reversal, replacement], lines: lines, revision: 4,
            balances: [fixture.cash.id: fixture.money(Int64.max - 5), fixture.equity.id: fixture.money(-Int64.max),
                       fixture.expenseAccount.id: fixture.money(5)]
        ))
    }

    @Test func rejectsInvalidOpeningOrderAndAnInconsistentOpeningCashBaseline() throws {
        let fixture = try Fixture()
        let opening = fixture.header(kind: .opening)
        let expense = fixture.header()
        let openingLines = [
            fixture.line(opening, .debit, fixture.cash.id, 1_000), fixture.line(opening, .credit, fixture.equity.id, 1_000),
        ]

        #expect(throws: LedgerIntegrityError.invalidOpening(opening.id)) {
            try LedgerIntegrity.check(fixture.records(
                entries: [expense, opening], lines: fixture.expenseLines(expense, units: 20) + openingLines, revision: 2
            ))
        }
        #expect(throws: LedgerIntegrityError.openingCashMismatch(expected: fixture.money(1_000), actual: fixture.money(900))) {
            try LedgerIntegrity.check(fixture.records(
                entries: [opening], lines: openingLines, revision: 1, openingCash: fixture.money(900),
                balances: [fixture.cash.id: fixture.money(1_000), fixture.equity.id: fixture.money(-1_000)]
            ))
        }
    }
}

private struct Fixture {
    let ledgerID = LedgerID()
    let cash: LedgerAccount
    let expenseAccount: LedgerAccount
    let equity: LedgerAccount
    let chart: ChartOfAccounts
    let day: AccountingDate

    init() throws {
        cash = LedgerAccount(id: AccountID(), ledgerID: ledgerID, classification: AccountClassification(type: .asset),
                             role: .posting, isCash: true)
        expenseAccount = LedgerAccount(id: AccountID(), ledgerID: ledgerID,
                                       classification: AccountClassification(type: .expense), role: .posting)
        equity = LedgerAccount(id: AccountID(), ledgerID: ledgerID,
                               classification: AccountClassification(type: .equity), role: .posting)
        chart = try ChartOfAccounts(ledgerID: ledgerID, accounts: [cash, expenseAccount, equity])
        day = try AccountingDate(key: 20_250_101)
    }

    func money(_ units: Int64) -> Money { Money(minorUnits: units, currency: .usd) }

    func account(id: AccountID = AccountID(), parent: AccountID) -> LedgerAccount {
        LedgerAccount(id: id, ledgerID: ledgerID, classification: AccountClassification(type: .asset),
                      role: .group, parentID: parent)
    }

    func header(
        id: JournalEntryID = JournalEntryID(), operation: OperationID = OperationID(),
        kind: JournalEntryKind = .activity, ledgerID: LedgerID? = nil
    ) -> LedgerIntegrityRecords.Entry {
        LedgerIntegrityRecords.Entry(
            id: id, kind: kind, operationID: operation, ledgerID: ledgerID ?? self.ledgerID,
            effectiveDate: day, baseCurrency: .usd
        )
    }

    func line(
        _ entry: LedgerIntegrityRecords.Entry, _ side: PostingSide, _ account: AccountID, _ units: Int64,
        id: PostingID = PostingID(), rawSide: String? = nil, currency: Currency = .usd, ledgerID: LedgerID? = nil
    ) -> LedgerIntegrityRecords.Line {
        let amount = Money(minorUnits: units, currency: currency)
        return LedgerIntegrityRecords.Line(
            id: id, entryID: entry.id, ledgerID: ledgerID ?? self.ledgerID, accountID: account,
            side: rawSide ?? side.rawValue, originalAmount: amount, baseAmount: amount
        )
    }

    func expenseLines(_ entry: LedgerIntegrityRecords.Entry, units: Int64) -> [LedgerIntegrityRecords.Line] {
        [line(entry, .debit, expenseAccount.id, units), line(entry, .credit, cash.id, units)]
    }

    func reversalLines(_ entry: LedgerIntegrityRecords.Entry, units: Int64) -> [LedgerIntegrityRecords.Line] {
        [line(entry, .credit, expenseAccount.id, units), line(entry, .debit, cash.id, units)]
    }

    func records(
        entries: [LedgerIntegrityRecords.Entry] = [], lines: [LedgerIntegrityRecords.Line] = [],
        accounts: [LedgerAccount]? = nil, revision: UInt64 = 0,
        openingCash: Money? = nil, balances: [AccountID: Money] = [:]
    ) -> LedgerIntegrityRecords {
        LedgerIntegrityRecords(
            ledgerID: ledgerID, baseCurrency: .usd, revision: revision, openingCash: openingCash ?? money(0),
            accounts: accounts ?? chart.accountsInRollupOrder, entries: entries, lines: lines, debitPositiveBalances: balances
        )
    }

    func expense(_ units: Int64, operation: OperationID = OperationID()) throws -> JournalEntry {
        let amount = money(units)
        let postings = try [(expenseAccount.id, PostingSide.debit), (cash.id, .credit)].map { id, side in
            try Posting(id: PostingID(), ledgerID: ledgerID, accountID: id, side: side,
                        originalAmount: amount, baseAmount: amount, ledgerCurrency: .usd, chart: chart)
        }
        return try JournalEntry(id: JournalEntryID(), operationID: operation, ledgerID: ledgerID,
                                effectiveDate: day, baseCurrency: .usd, postings: postings, chart: chart)
    }
}
