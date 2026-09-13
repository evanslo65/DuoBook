import FinancialCore
import LedgerDomain
import Testing

struct OpeningPositionsTests {
    @Test func creditsOpeningEquityAndCountsOnlyEligibleOpeningCash() async throws {
        let fixture = try Fixture()
        let ledger = try fixture.ledger()
        let request = try fixture.opening([
            fixture.position(fixture.wallet, 10_000), fixture.position(fixture.bank, 100_000),
            fixture.position(fixture.property, 50_000), fixture.position(fixture.debt, 40_000),
        ])
        let receipt = try await ledger.applyOpeningPositions(request)
        let entry = receipt.entry
        let snapshot = await ledger.snapshot()

        #expect(entry.kind == .opening)
        #expect(entry.effectiveDate == request.effectiveDate)
        #expect(entry.postings.map(\.accountID) == [
            fixture.wallet, fixture.bank, fixture.property, fixture.debt, fixture.equity,
        ])
        #expect(entry.postings.map(\.side) == [.debit, .debit, .debit, .credit, .credit])
        #expect(entry.postings.last?.id == request.equityPostingID)
        #expect(entry.postings.last?.baseAmount.minorUnits == 120_000)
        #expect(snapshot.entries == [entry])
        #expect(snapshot.activityEntries.isEmpty)
        #expect(snapshot.openingCash == Money(minorUnits: 110_000, currency: .twd))
        #expect(snapshot.debitPositiveBalances[fixture.debt]?.minorUnits == -40_000)
        #expect(snapshot.debitPositiveBalances[fixture.equity]?.minorUnits == -120_000)
    }

    @Test func debitsOpeningEquityWhenDebtsExceedAssets() async throws {
        let fixture = try Fixture()
        let ledger = try fixture.ledger()
        let opening = try fixture.opening([
            fixture.position(fixture.wallet, 1_000), fixture.position(fixture.debt, 4_000),
        ])

        let result = try await ledger.applyOpeningPositions(opening)
        #expect(result.entry.postings.last?.accountID == fixture.equity)
        #expect(result.entry.postings.last?.side == .debit)
        #expect(result.entry.postings.last?.baseAmount.minorUnits == 3_000)
        #expect((await ledger.snapshot()).debitPositiveBalances[fixture.equity]?.minorUnits == 3_000)
    }

    @Test func omitsOpeningEquityWhenAssetsAndDebtsMatch() async throws {
        let fixture = try Fixture()
        let ledger = try fixture.ledger()
        let opening = try fixture.opening([
            fixture.position(fixture.property, 4_000), fixture.position(fixture.debt, 4_000),
        ])

        let result = try await ledger.applyOpeningPositions(opening)
        #expect(result.entry.postings.map(\.accountID) == [fixture.property, fixture.debt])
        #expect((await ledger.snapshot()).openingCash == Money(minorUnits: 0, currency: .twd))
    }

    @Test func openingCashRemainsTheBaselineAfterSameDayActivity() async throws {
        let fixture = try Fixture()
        let ledger = try fixture.ledger()
        let opening = try fixture.opening([fixture.position(fixture.wallet, 5_000)])
        let start = try await ledger.applyOpeningPositions(opening)
        let expense = try fixture.expenseEntry(on: opening.effectiveDate)
        let later = try await ledger.apply(expense)
        let snapshot = await ledger.snapshot()

        #expect(later.revision == 2)
        #expect(expense.kind == .activity)
        #expect(snapshot.entries == [start.entry, expense])
        #expect(snapshot.activityEntries == [expense])
        #expect(snapshot.openingCash.minorUnits == 5_000)
        #expect(snapshot.debitPositiveBalances[fixture.wallet]?.minorUnits == 4_900)
        #expect(try await ledger.applyOpeningPositions(opening) == start)
        #expect(await ledger.snapshot() == snapshot)
    }

    @Test func rejectsActivityBeforeTheOpeningDay() async throws {
        let fixture = try Fixture()
        let ledger = try fixture.ledger()
        let opening = try fixture.opening([fixture.position(fixture.wallet, 1_000)])
        _ = try await ledger.applyOpeningPositions(opening)
        let before = await ledger.snapshot()
        let earlier = try AccountingDate(key: 20_241_231)
        let expense = try fixture.expenseEntry(on: earlier)

        await #expect(throws: InMemoryLedgerError.activityBeforeOpening(
            effectiveDate: earlier, openingDate: opening.effectiveDate
        )) { try await ledger.apply(expense) }
        #expect(await ledger.snapshot() == before)
    }

    @Test func rejectsAddingOpeningPositionsAfterOrdinaryActivity() async throws {
        let fixture = try Fixture()
        let ledger = try fixture.ledger()
        let opening = try fixture.opening([fixture.position(fixture.wallet, 1_000)])
        _ = try await ledger.apply(fixture.expenseEntry(on: opening.effectiveDate))
        let before = await ledger.snapshot()

        await #expect(throws: OpeningPositionsError.mustBeFirst) {
            try await ledger.applyOpeningPositions(opening)
        }
        #expect(await ledger.snapshot() == before)
        #expect(before.openingCash.minorUnits == 0)
    }

    @Test func rejectsASecondOpeningAndAChangedRetryWithoutChangingBalances() async throws {
        let fixture = try Fixture()
        let ledger = try fixture.ledger()
        let opening = try fixture.opening([fixture.position(fixture.wallet, 1_000)])
        _ = try await ledger.applyOpeningPositions(opening)
        let before = await ledger.snapshot()
        let newOpening = try fixture.opening([fixture.position(fixture.wallet, 1_000)])
        let changed = try fixture.opening([fixture.position(fixture.wallet, 2_000)], operationID: opening.operationID)

        await #expect(throws: OpeningPositionsError.mustBeFirst) {
            try await ledger.applyOpeningPositions(newOpening)
        }
        await #expect(throws: InMemoryLedgerError.operationConflict(opening.operationID)) {
            try await ledger.applyOpeningPositions(changed)
        }
        #expect(await ledger.snapshot() == before)
    }

    @Test func cannotApplyAnOpeningEntryThroughTheActivityPath() async throws {
        let fixture = try Fixture()
        let first = try fixture.ledger()
        let result = try await first.applyOpeningPositions(fixture.opening([fixture.position(fixture.wallet, 1_000)]))
        let second = try fixture.ledger()

        await #expect(throws: InMemoryLedgerError.openingRequiresOpeningOperation) {
            try await second.apply(result.entry)
        }
        let snapshot = await second.snapshot()
        #expect(snapshot.entries.isEmpty)
        #expect(snapshot.openingCash.minorUnits == 0)
    }

    @Test func rejectsInvalidAccountsAndDuplicatePositionsWithoutApplyingAnyLines() async throws {
        let fixture = try Fixture()
        let ledger = try fixture.ledger()
        let before = await ledger.snapshot()
        let wallet = fixture.position(fixture.wallet, 1_000)
        let expense = fixture.position(fixture.expense, 500)
        let invalidPosition = try fixture.opening([wallet, expense])
        let duplicate = try fixture.opening([wallet, fixture.position(fixture.wallet, 250)])
        let invalidEquity = try fixture.opening([wallet], equityAccountID: fixture.property)

        await #expect(throws: OpeningPositionsError.invalidPositionAccount(fixture.expense)) {
            try await ledger.applyOpeningPositions(invalidPosition)
        }
        await #expect(throws: OpeningPositionsError.duplicatePosition(fixture.wallet)) {
            try await ledger.applyOpeningPositions(duplicate)
        }
        await #expect(throws: OpeningPositionsError.invalidEquityAccount(fixture.property)) {
            try await ledger.applyOpeningPositions(invalidEquity)
        }
        #expect(await ledger.snapshot() == before)
    }

    @Test func rejectsInvalidAmountsAndOpeningTotalOverflowAtomically() async throws {
        let fixture = try Fixture()
        let ledger = try fixture.ledger()
        let before = await ledger.snapshot()
        let zero = try fixture.opening([fixture.position(fixture.wallet, 0)])
        let empty = try fixture.opening([])
        let wrongCurrency = try fixture.opening([
            OpeningPosition(postingID: PostingID(), accountID: fixture.wallet,
                            amount: Money(minorUnits: 100, currency: .usd)),
        ])
        let overflow = try fixture.opening([
            fixture.position(fixture.wallet, .max), fixture.position(fixture.bank, 1),
        ])

        await #expect(throws: OpeningPositionsError.emptyPositions) {
            try await ledger.applyOpeningPositions(empty)
        }
        await #expect(throws: PostingValidationError.nonpositiveOriginalAmount) {
            try await ledger.applyOpeningPositions(zero)
        }
        await #expect(throws: PostingValidationError.originalCurrencyMismatch(expected: .twd, actual: .usd)) {
            try await ledger.applyOpeningPositions(wrongCurrency)
        }
        await #expect(throws: JournalEntryValidationError.totalOverflow(side: .debit)) {
            try await ledger.applyOpeningPositions(overflow)
        }
        #expect(await ledger.snapshot() == before)
    }

    @Test func rejectsCashEligibilityOnAGroupOrLiabilityAccount() {
        let ledgerID = LedgerID()
        for (role, type) in [(AccountRole.group, AccountType.asset), (.posting, .liability)] {
            let account = LedgerAccount(
                id: AccountID(), ledgerID: ledgerID, classification: AccountClassification(type: type),
                role: role, isCash: true
            )
            #expect(throws: AccountValidationError.invalidCashAccount(account.id)) {
                try ChartOfAccounts(ledgerID: ledgerID, accounts: [account])
            }
        }
    }

    @Test func followsTheNormalSideOfAContraAssetWithoutCountingItAsCash() async throws {
        let fixture = try Fixture()
        let ledger = try fixture.ledger()
        let opening = try fixture.opening([
            fixture.position(fixture.property, 4_000), fixture.position(fixture.depreciation, 500),
        ])

        let result = try await ledger.applyOpeningPositions(opening)
        #expect(result.entry.postings.map(\.side) == [.debit, .credit, .credit])
        #expect(result.entry.postings.last?.baseAmount.minorUnits == 3_500)
        #expect((await ledger.snapshot()).openingCash.minorUnits == 0)
    }
}

private struct Fixture {
    let ledgerID = LedgerID()
    let wallet = AccountID()
    let bank = AccountID()
    let property = AccountID()
    let debt = AccountID()
    let equity = AccountID()
    let expense = AccountID()
    let depreciation = AccountID()

    func ledger() throws -> InMemoryLedger {
        try InMemoryLedger(chart: chart(), baseCurrency: .twd)
    }

    func position(_ account: AccountID, _ units: Int64) -> OpeningPosition {
        OpeningPosition(postingID: PostingID(), accountID: account, amount: Money(minorUnits: units, currency: .twd))
    }

    func opening(
        _ positions: [OpeningPosition],
        equityAccountID: AccountID? = nil,
        operationID: OperationID = OperationID()
    ) throws -> OpeningPositions {
        try OpeningPositions(
            id: JournalEntryID(), operationID: operationID, effectiveDate: AccountingDate(key: 20_250_101),
            positions: positions, equityAccountID: equityAccountID ?? equity, equityPostingID: PostingID()
        )
    }

    func expenseEntry(on date: AccountingDate) throws -> JournalEntry {
        let chart = try chart()
        let amount = Money(minorUnits: 100, currency: .twd)
        let debit = try Posting(
            id: PostingID(), ledgerID: ledgerID, accountID: expense, side: .debit,
            originalAmount: amount, baseAmount: amount, ledgerCurrency: .twd, chart: chart
        )
        let credit = try Posting(
            id: PostingID(), ledgerID: ledgerID, accountID: wallet, side: .credit,
            originalAmount: amount, baseAmount: amount, ledgerCurrency: .twd, chart: chart
        )
        return try JournalEntry(
            id: JournalEntryID(), operationID: OperationID(), ledgerID: ledgerID,
            effectiveDate: date, baseCurrency: .twd, postings: [debit, credit], chart: chart
        )
    }

    private func chart() throws -> ChartOfAccounts {
        try ChartOfAccounts(ledgerID: ledgerID, accounts: [
            account(wallet, .asset, isCash: true), account(bank, .asset, isCash: true),
            account(property, .asset), account(debt, .liability), account(equity, .equity),
            account(expense, .expense), account(depreciation, .asset, normalSide: .credit),
        ])
    }

    private func account(
        _ id: AccountID, _ type: AccountType, normalSide: PostingSide? = nil, isCash: Bool = false
    ) -> LedgerAccount {
        LedgerAccount(
            id: id, ledgerID: ledgerID, classification: AccountClassification(type: type, normalSide: normalSide),
            role: .posting, isCash: isCash
        )
    }
}
