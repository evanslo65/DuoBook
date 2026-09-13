import FinancialCore
import LedgerDomain
import Testing

struct JournalCorrectionTests {
    @Test func undoKeepsTheOriginalAndSwapsEverySideWithoutChangingAmounts() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let original = try fixture.entry([
            fixture.posting(fixture.expense, .debit, 75),
            fixture.posting(fixture.expense, .debit, 25),
            fixture.posting(fixture.cash, .credit, 100),
        ])
        _ = try await ledger.apply(original)
        let request = try fixture.correction(original)

        let result = try await ledger.applyCorrection(request)
        let reversal = result.reversal
        #expect(result.revision == 2)
        #expect(result.replacement == nil)
        #expect(reversal.kind == .reversal(of: original.id))
        #expect(reversal.effectiveDate == request.effectiveDate)
        #expect(reversal.postings.map(\.id) == request.reversalPostingIDs)
        #expect(reversal.postings.map(\.accountID) == [fixture.expense, fixture.expense, fixture.cash])
        #expect(reversal.postings.map(\.side) == [.credit, .credit, .debit])
        #expect(reversal.postings.map(\.originalAmount) == original.postings.map(\.originalAmount))
        #expect(reversal.postings.map(\.baseAmount) == original.postings.map(\.baseAmount))

        let snapshot = await ledger.snapshot()
        #expect(snapshot.entries == [original, reversal])
        #expect(snapshot.activityEntries == [original, reversal])
        #expect(snapshot.debitPositiveBalances[fixture.cash]?.minorUnits == 0)
        #expect(snapshot.debitPositiveBalances[fixture.expense]?.minorUnits == 0)
    }

    @Test func editAppliesTheReversalAndReplacementInOneRevision() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let original = try fixture.expenseEntry(100)
        _ = try await ledger.apply(original)
        let operationID = OperationID()
        let replacement = try fixture.expenseEntry(160, operationID: operationID)
        let request = try fixture.correction(original, operationID: operationID, replacement: replacement)
        let before = await ledger.snapshot()

        let result = try await ledger.applyCorrection(request)
        let stored = try #require(result.replacement)
        let snapshot = await ledger.snapshot()
        #expect(result.revision == before.revision + 1)
        #expect(snapshot.revision == result.revision)
        #expect(stored.kind == .replacement(of: original.id))
        #expect(stored.postings == replacement.postings)
        #expect(stored.id == replacement.id)
        #expect(snapshot.entries == [original, result.reversal, stored])
        #expect(snapshot.debitPositiveBalances[fixture.cash]?.minorUnits == -160)
        #expect(snapshot.debitPositiveBalances[fixture.expense]?.minorUnits == 160)
    }

    @Test func correctingAReplacementExtendsTheChainAndUsesItsOwnAmounts() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let original = try fixture.expenseEntry(100)
        _ = try await ledger.apply(original)
        let operationID = OperationID()
        let replacement = try fixture.expenseEntry(160, operationID: operationID)
        let first = try await ledger.applyCorrection(fixture.correction(
            original, operationID: operationID, replacement: replacement
        ))
        let postedReplacement = try #require(first.replacement)
        let second = try await ledger.applyCorrection(fixture.correction(postedReplacement))

        let snapshot = await ledger.snapshot()
        #expect(second.reversal.kind == .reversal(of: replacement.id))
        #expect(second.reversal.postings.map(\.baseAmount.minorUnits) == [160, 160])
        #expect(snapshot.entries == [original, first.reversal, postedReplacement, second.reversal])
        #expect(snapshot.debitPositiveBalances[fixture.expense]?.minorUnits == 0)
    }

    @Test func identicalRetryReturnsTheOriginalResultAndChangedRetryConflicts() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let original = try fixture.expenseEntry(100)
        _ = try await ledger.apply(original)
        let request = try fixture.correction(original)
        let first = try await ledger.applyCorrection(request)
        _ = try await ledger.apply(fixture.expenseEntry(10))
        let before = await ledger.snapshot()
        let changed = try fixture.correction(original, operationID: request.operationID)

        #expect(try await ledger.applyCorrection(request) == first)
        await #expect(throws: InMemoryLedgerError.operationConflict(request.operationID)) {
            try await ledger.applyCorrection(changed)
        }
        #expect(await ledger.snapshot() == before)
    }

    @Test func onlyOneOfTwoCompetingReversalsCommits() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let original = try fixture.expenseEntry(100)
        _ = try await ledger.apply(original)
        let first = try fixture.correction(original)
        let second = try fixture.correction(original)

        async let firstResult = outcome(for: first, in: ledger)
        async let secondResult = outcome(for: second, in: ledger)
        let outcomes = await [firstResult, secondResult]
        let expected = "already reversed"
        #expect(outcomes.filter { $0 == "applied" }.count == 1)
        #expect(outcomes.filter { $0 == expected }.count == 1)
        let snapshot = await ledger.snapshot()
        #expect(snapshot.revision == 2)
        #expect(snapshot.entries.count == 2)
        #expect(snapshot.debitPositiveBalances[fixture.cash]?.minorUnits == 0)
    }

    @Test func rejectsSelfLinksAndForwardReferences() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let original = try fixture.expenseEntry(100)
        let unknown = try fixture.correction(original)
        await #expect(throws: JournalCorrectionError.originalNotFound(original.id)) {
            try await ledger.applyCorrection(unknown)
        }
        _ = try await ledger.apply(original)
        let selfLink = try fixture.correction(original, reversalID: original.id)
        let before = await ledger.snapshot()

        await #expect(throws: JournalCorrectionError.cyclicLink(original.id)) {
            try await ledger.applyCorrection(selfLink)
        }
        #expect(await ledger.snapshot() == before)
    }

    @Test func rejectsReusingAnAncestorIDInAReplacementChain() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let original = try fixture.expenseEntry(100)
        _ = try await ledger.apply(original)
        let operationID = OperationID()
        let replacement = try fixture.expenseEntry(160, operationID: operationID)
        let edit = try await ledger.applyCorrection(fixture.correction(
            original, operationID: operationID, replacement: replacement
        ))
        let postedReplacement = try #require(edit.replacement)
        let nextID = OperationID()
        let cycle = try fixture.expenseEntry(170, id: original.id, operationID: nextID)
        let request = try fixture.correction(postedReplacement, operationID: nextID, replacement: cycle)
        let before = await ledger.snapshot()

        await #expect(throws: InMemoryLedgerError.duplicateEntry(original.id)) {
            try await ledger.applyCorrection(request)
        }
        #expect(await ledger.snapshot() == before)
    }

    @Test func rejectsReversingOpeningEntriesAndReversalEntries() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let opening = try await ledger.applyOpeningPositions(fixture.opening())
        let original = try fixture.expenseEntry(20)
        _ = try await ledger.apply(original)
        let undo = try await ledger.applyCorrection(fixture.correction(original))
        let before = await ledger.snapshot()

        for target in [opening.entry, undo.reversal] {
            let request = try fixture.correction(target)
            await #expect(throws: JournalCorrectionError.ineligibleOriginal(target.id)) {
                try await ledger.applyCorrection(request)
            }
        }
        #expect(await ledger.snapshot() == before)
        #expect(before.openingCash.minorUnits == 100)
    }

    @Test func rejectsAPartialCorrectionIfTheReplacementReusesAPostingID() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let original = try fixture.expenseEntry(100)
        _ = try await ledger.apply(original)
        let operationID = OperationID()
        let invalid = try fixture.entry(original.postings, operationID: operationID)
        let request = try fixture.correction(original, operationID: operationID, replacement: invalid)
        let before = await ledger.snapshot()

        await #expect(throws: InMemoryLedgerError.duplicatePosting(original.postings[0].id)) {
            try await ledger.applyCorrection(request)
        }
        #expect(await ledger.snapshot() == before)
        let valid = try fixture.expenseEntry(120, operationID: operationID)
        let retry = try await ledger.applyCorrection(fixture.correction(
            original, operationID: operationID, replacement: valid
        ))
        #expect(retry.revision == 2)
        #expect((await ledger.snapshot()).debitPositiveBalances[fixture.expense]?.minorUnits == 120)
    }

    @Test func rejectsAnOverflowingCorrectionWithoutConsumingItsReversal() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        _ = try await ledger.apply(fixture.transfer(.max))
        let original = try fixture.expenseEntry(10)
        _ = try await ledger.apply(original)
        let operationID = OperationID()
        let extra = try fixture.transfer(5, offset: fixture.reserve, operationID: operationID)
        let edit = try fixture.correction(original, operationID: operationID, replacement: extra)
        let before = await ledger.snapshot()

        await #expect(throws: InMemoryLedgerError.balanceOverflow(fixture.cash)) {
            try await ledger.applyCorrection(edit)
        }
        #expect(await ledger.snapshot() == before)
        let undo = try await ledger.applyCorrection(fixture.correction(original))
        #expect(undo.revision == 3)
        #expect((await ledger.snapshot()).debitPositiveBalances[fixture.cash]?.minorUnits == .max)
    }

    @Test func anAtomicEditCanOffsetAnIntermediateOverflow() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let original = try fixture.expenseEntry(10)
        _ = try await ledger.apply(original)
        _ = try await ledger.apply(fixture.transfer(.max))
        _ = try await ledger.apply(fixture.transfer(10, offset: fixture.reserve))

        let operationID = OperationID()
        let replacement = try fixture.expenseEntry(15, operationID: operationID)
        let result = try await ledger.applyCorrection(fixture.correction(
            original, operationID: operationID, replacement: replacement
        ))

        #expect(result.revision == 4)
        #expect((await ledger.snapshot()).debitPositiveBalances[fixture.cash]?.minorUnits == Int64.max - 5)
        #expect((await ledger.snapshot()).debitPositiveBalances[fixture.expense]?.minorUnits == 15)
    }

    @Test func anExactAtomicEditAllowsTheNetMovementToExceedInt64WhenTheFinalBalanceFits() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let original = try fixture.expenseEntry(.max)
        _ = try await ledger.apply(original)
        let operationID = OperationID()
        let replacement = try fixture.transfer(.max, operationID: operationID)
        let result = try await ledger.applyCorrection(fixture.correction(
            original, operationID: operationID, replacement: replacement
        ))

        #expect(result.revision == 2)
        #expect((await ledger.snapshot()).debitPositiveBalances[fixture.cash]?.minorUnits == .max)
        #expect((await ledger.snapshot()).debitPositiveBalances[fixture.expense]?.minorUnits == 0)
    }

    @Test func rejectsMalformedCorrectionRequests() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let original = try fixture.expenseEntry(100)
        _ = try await ledger.apply(original)
        let before = await ledger.snapshot()
        let earlier = try AccountingDate(key: 20_241_231)
        let backdated = try fixture.correction(original, effectiveDate: earlier)
        let tooFewIDs = try fixture.correction(original, postingIDs: [PostingID()])
        let operationID = OperationID()
        let replacement = try fixture.expenseEntry(150)
        let unrelated = try fixture.correction(original, operationID: operationID, replacement: replacement)

        await #expect(throws: JournalCorrectionError.reversalBeforeOriginal(original.id)) {
            try await ledger.applyCorrection(backdated)
        }
        await #expect(throws: JournalCorrectionError.reversalPostingCountMismatch(expected: 2, actual: 1)) {
            try await ledger.applyCorrection(tooFewIDs)
        }
        await #expect(throws: JournalCorrectionError.replacementOperationMismatch(
            expected: operationID, actual: replacement.operationID
        )) { try await ledger.applyCorrection(unrelated) }
        #expect(await ledger.snapshot() == before)
    }

    @Test func linkedEntriesCannotBeReplayedThroughOrdinaryApplication() async throws {
        let fixture = try Fixture()
        let ledger = fixture.ledger()
        let original = try fixture.expenseEntry(100)
        _ = try await ledger.apply(original)
        let operationID = OperationID()
        let replacement = try fixture.expenseEntry(160, operationID: operationID)
        let edit = try await ledger.applyCorrection(fixture.correction(
            original, operationID: operationID, replacement: replacement
        ))
        let other = fixture.ledger()
        let linkedReplacement = try #require(edit.replacement)
        for entry in [edit.reversal, linkedReplacement] {
            await #expect(throws: InMemoryLedgerError.correctionRequiresCorrectionOperation) {
                try await other.apply(entry)
            }
        }
        #expect((await other.snapshot()).entries.isEmpty)
    }

    private func outcome(for request: JournalCorrection, in ledger: InMemoryLedger) async -> String {
        do {
            _ = try await ledger.applyCorrection(request)
            return "applied"
        } catch JournalCorrectionError.alreadyReversed(let id) where id == request.originalEntryID {
            return "already reversed"
        } catch {
            return "unexpected error"
        }
    }
}

private struct Fixture {
    let ledgerID = LedgerID()
    let cash = AccountID()
    let equity = AccountID()
    let expense = AccountID()
    let reserve = AccountID()
    let chart: ChartOfAccounts
    let day: AccountingDate

    init() throws {
        day = try AccountingDate(key: 20_250_101)
        chart = try ChartOfAccounts(ledgerID: ledgerID, accounts: [
            LedgerAccount(id: cash, ledgerID: ledgerID, classification: AccountClassification(type: .asset),
                          role: .posting, isCash: true),
            LedgerAccount(id: equity, ledgerID: ledgerID, classification: AccountClassification(type: .equity), role: .posting),
            LedgerAccount(id: expense, ledgerID: ledgerID, classification: AccountClassification(type: .expense), role: .posting),
            LedgerAccount(id: reserve, ledgerID: ledgerID, classification: AccountClassification(type: .equity), role: .posting),
        ])
    }

    func ledger() -> InMemoryLedger {
        InMemoryLedger(chart: chart, baseCurrency: .usd)
    }

    func posting(_ accountID: AccountID, _ side: PostingSide, _ units: Int64) throws -> Posting {
        let amount = Money(minorUnits: units, currency: .usd)
        return try Posting(
            id: PostingID(), ledgerID: ledgerID, accountID: accountID, side: side,
            originalAmount: amount, baseAmount: amount, ledgerCurrency: .usd, chart: chart
        )
    }

    func entry(
        _ postings: [Posting], id: JournalEntryID = JournalEntryID(), operationID: OperationID = OperationID()
    ) throws -> JournalEntry {
        try JournalEntry(
            id: id, operationID: operationID, ledgerID: ledgerID, effectiveDate: day,
            baseCurrency: .usd, postings: postings, chart: chart
        )
    }

    func expenseEntry(
        _ units: Int64, id: JournalEntryID = JournalEntryID(), operationID: OperationID = OperationID()
    ) throws -> JournalEntry {
        try entry([posting(expense, .debit, units), posting(cash, .credit, units)], id: id, operationID: operationID)
    }

    func transfer(_ units: Int64, offset: AccountID? = nil, operationID: OperationID = OperationID()) throws -> JournalEntry {
        try entry([posting(cash, .debit, units), posting(offset ?? equity, .credit, units)], operationID: operationID)
    }

    func opening() -> OpeningPositions {
        OpeningPositions(
            id: JournalEntryID(), operationID: OperationID(), effectiveDate: day,
            positions: [OpeningPosition(postingID: PostingID(), accountID: cash, amount: Money(minorUnits: 100, currency: .usd))],
            equityAccountID: equity, equityPostingID: PostingID()
        )
    }

    func correction(
        _ original: JournalEntry, reversalID: JournalEntryID = JournalEntryID(), operationID: OperationID = OperationID(),
        effectiveDate: AccountingDate? = nil, postingIDs: [PostingID]? = nil, replacement: JournalEntry? = nil
    ) throws -> JournalCorrection {
        JournalCorrection(
            originalEntryID: original.id, reversalEntryID: reversalID, operationID: operationID,
            effectiveDate: effectiveDate ?? day, reversalPostingIDs: postingIDs ?? original.postings.map { _ in PostingID() },
            replacement: replacement
        )
    }
}
