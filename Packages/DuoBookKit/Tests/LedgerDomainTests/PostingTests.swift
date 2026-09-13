import FinancialCore
import LedgerDomain
import Testing

struct PostingTests {
    @Test(arguments: [
        (PostingSide.debit, Currency.usd, Int64(1)),
        (.credit, .usd, .max),
        (.debit, .twd, .max),
        (.credit, .twd, 1),
    ])
    func preservesPositiveAmountsAndEitherSide(side: PostingSide, currency: Currency, units: Int64) throws {
        let fixture = try Fixture(currency: currency)
        let id = PostingID()
        let amount = Money(minorUnits: units, currency: currency)

        let posting = try fixture.posting(id: id, side: side, original: amount, base: amount)

        #expect(posting.id == id)
        #expect(posting.ledgerID == fixture.ledgerID)
        #expect(posting.accountID == fixture.account.id)
        #expect(posting.side == side)
        #expect(posting.originalAmount == amount)
        #expect(posting.baseAmount == amount)
    }

    @Test func parsesExplicitDebitAndCreditSides() throws {
        #expect(try PostingSide(validating: "debit") == .debit)
        #expect(try PostingSide(validating: "credit") == .credit)
    }

    @Test(arguments: ["", "unknown", "Credit", "debit "])
    func rejectsInvalidRawSides(rawSide: String) {
        #expect(throws: PostingValidationError.invalidSide(rawSide)) {
            try PostingSide(validating: rawSide)
        }
    }

    @Test(arguments: [Int64(0), -1, .min])
    func rejectsNonpositiveOriginalAmount(units: Int64) throws {
        let fixture = try Fixture()
        let invalid = Money(minorUnits: units, currency: .usd)
        #expect(throws: PostingValidationError.nonpositiveOriginalAmount) {
            try fixture.posting(original: invalid)
        }
    }

    @Test(arguments: [Int64(0), -1, .min])
    func rejectsNonpositiveBaseAmount(units: Int64) throws {
        let fixture = try Fixture()
        let invalid = Money(minorUnits: units, currency: .usd)
        #expect(throws: PostingValidationError.nonpositiveBaseAmount) {
            try fixture.posting(base: invalid)
        }
    }

    @Test func rejectsForeignOriginalCurrency() throws {
        let fixture = try Fixture()
        let foreign = Money(minorUnits: 100, currency: .twd)
        #expect(throws: PostingValidationError.originalCurrencyMismatch(expected: .usd, actual: .twd)) {
            try fixture.posting(original: foreign)
        }
    }

    @Test func rejectsForeignBaseCurrency() throws {
        let fixture = try Fixture(currency: .twd)
        let foreign = Money(minorUnits: 100, currency: .usd)
        #expect(throws: PostingValidationError.baseCurrencyMismatch(expected: .twd, actual: .usd)) {
            try fixture.posting(base: foreign)
        }
    }

    @Test func rejectsMatchingAmountsInTheWrongLedgerCurrency() throws {
        let fixture = try Fixture()
        let foreign = Money(minorUnits: 100, currency: .twd)
        #expect(throws: PostingValidationError.originalCurrencyMismatch(expected: .usd, actual: .twd)) {
            try fixture.posting(original: foreign, base: foreign)
        }
    }

    @Test func rejectsDifferentValuesInTheSameCurrency() throws {
        let fixture = try Fixture()
        let base = Money(minorUnits: 101, currency: .usd)
        #expect(throws: PostingValidationError.sameCurrencyAmountMismatch(original: 100, base: 101)) {
            try fixture.posting(base: base)
        }
    }

    @Test func rejectsGroupPostingTargets() throws {
        let fixture = try Fixture(role: .group)
        #expect(throws: AccountValidationError.groupAccountCannotReceivePostings(fixture.account.id)) {
            try fixture.posting()
        }
    }

    @Test func rejectsMissingPostingTargets() throws {
        let fixture = try Fixture()
        let missing = AccountID()
        #expect(throws: AccountValidationError.accountNotFound(missing)) {
            try fixture.posting(accountID: missing)
        }
    }

    @Test func rejectsUsingAnAccountChartFromAnotherLedger() throws {
        let fixture = try Fixture()
        let otherLedger = LedgerID()
        #expect(throws: AccountValidationError.postingLedgerMismatch(expected: fixture.ledgerID, actual: otherLedger)) {
            try fixture.posting(ledgerID: otherLedger)
        }
    }
}

private struct Fixture {
    let ledgerID: LedgerID
    let currency: Currency
    let account: LedgerAccount
    let chart: ChartOfAccounts

    init(currency: Currency = .usd, role: AccountRole = .posting) throws {
        let ledgerID = LedgerID()
        let account = LedgerAccount(
            id: AccountID(), ledgerID: ledgerID, classification: AccountClassification(type: .asset), role: role
        )
        self.ledgerID = ledgerID
        self.currency = currency
        self.account = account
        self.chart = try ChartOfAccounts(ledgerID: ledgerID, accounts: [account])
    }

    func posting(
        id: PostingID = PostingID(),
        ledgerID: LedgerID? = nil,
        accountID: AccountID? = nil,
        side: PostingSide = .debit,
        original: Money? = nil,
        base: Money? = nil
    ) throws -> Posting {
        let amount = Money(minorUnits: 100, currency: currency)
        return try Posting(
            id: id,
            ledgerID: ledgerID ?? self.ledgerID,
            accountID: accountID ?? account.id,
            side: side,
            originalAmount: original ?? amount,
            baseAmount: base ?? amount,
            ledgerCurrency: currency,
            chart: chart
        )
    }
}
