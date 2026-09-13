import FinancialCore
import FinancialReporting
import Foundation
import LedgerDomain
import Testing

struct V01AcceptanceTests {
    // Q354, Q357, Q405, Q406. Dataset A inputs are in whole units. Expectations are independent minor units.
    @Test(arguments: [Currency.twd, .usd])
    func datasetAReplaysThroughTheProductionLedger(currency: Currency) async throws {
        let fixture = try DatasetA(currency: currency)
        let ledger = fixture.ledger()
        _ = try await ledger.applyOpeningPositions(fixture.opening())
        try await ledger.checkIntegrity()
        #expect((await ledger.snapshot()).openingCash == Money(minorUnits: 11_000_000, currency: currency))

        for step in DatasetA.activity {
            _ = try await ledger.apply(fixture.entry(step))
            try await ledger.checkIntegrity()
            let balances = try BalanceAggregation(snapshot: await ledger.snapshot(), chart: fixture.chart)
            #expect(balances.normalBalances[fixture.accountID(.cashGroup)]?.minorUnits == step.expectedCash)
        }

        let snapshot = await ledger.snapshot()
        let balances = try BalanceAggregation(snapshot: snapshot, chart: fixture.chart)
        #expect(snapshot.revision == 10)
        #expect(snapshot.activityEntries.count == 9)
        #expect(balances.normalBalances[fixture.accountID(.bank)]?.minorUnits == 16_750_000)
        #expect(balances.normalBalances[fixture.accountID(.wallet)]?.minorUnits == 1_200_000)
        #expect(balances.normalBalances[fixture.accountID(.equipment)]?.minorUnits == 3_000_000)
        #expect(balances.normalBalances[fixture.accountID(.card)]?.minorUnits == 200_000)
        #expect(balances.normalBalances[fixture.accountID(.loan)]?.minorUnits == 4_500_000)
        #expect(balances.normalBalances[fixture.accountID(.cashGroup)]?.minorUnits == 17_950_000)
        #expect(balances.typeTotals[.asset]?.minorUnits == 20_950_000)
        #expect(balances.typeTotals[.liability]?.minorUnits == 4_700_000)
        #expect(balances.typeTotals[.equity]?.minorUnits == 11_000_000)
        #expect(balances.typeTotals[.income]?.minorUnits == 8_000_000)
        #expect(balances.typeTotals[.expense]?.minorUnits == 2_750_000)
        let netDebits = balances.directDebitPositiveBalances.values.map(\.minorUnits).filter { $0 > 0 }
        let netCredits = balances.directDebitPositiveBalances.values.map(\.minorUnits).filter { $0 < 0 }
        #expect(netDebits.reduce(0, +) == 23_700_000)
        #expect(netCredits.reduce(0, +) == -23_700_000)

        let cutoff = try AccountingDate(year: 2025, month: 1, day: 10)
        let throughTransfer = try BalanceAggregation(snapshot: snapshot, chart: fixture.chart, through: cutoff)
        #expect(throughTransfer.normalBalances[fixture.accountID(.bank)]?.minorUnits == 15_500_000)
        #expect(throughTransfer.normalBalances[fixture.accountID(.wallet)]?.minorUnits == 1_200_000)
        #expect(throughTransfer.normalBalances[fixture.accountID(.cashGroup)]?.minorUnits == 16_700_000)
    }

    // Q21, Q406. Exercise each currency as both the accepted and rejected denomination.
    @Test(arguments: [Currency.twd, .usd])
    func populatedBookRejectsTheOtherCurrencyWithoutChangingState(catalogCurrency: Currency) async throws {
        let fixture = try DatasetA(currency: catalogCurrency)
        let ledger = fixture.ledger()
        _ = try await ledger.applyOpeningPositions(fixture.opening())
        let sale = try #require(DatasetA.activity.first)
        _ = try await ledger.apply(fixture.entry(sale))
        let before = await ledger.snapshot()
        let other: Currency = catalogCurrency == .twd ? .usd : .twd
        let native = Money(minorUnits: 100, currency: catalogCurrency)
        let foreign = Money(minorUnits: 100, currency: other)

        #expect(throws: PostingValidationError.originalCurrencyMismatch(expected: catalogCurrency, actual: other)) {
            try Posting(
                id: fixture.id(4, 101), ledgerID: fixture.ledgerID, accountID: fixture.accountID(.bank),
                side: .debit, originalAmount: foreign, baseAmount: native,
                ledgerCurrency: catalogCurrency, chart: fixture.chart
            )
        }
        #expect(throws: PostingValidationError.baseCurrencyMismatch(expected: catalogCurrency, actual: other)) {
            try Posting(
                id: fixture.id(4, 101), ledgerID: fixture.ledgerID, accountID: fixture.accountID(.bank),
                side: .debit, originalAmount: native, baseAmount: foreign,
                ledgerCurrency: catalogCurrency, chart: fixture.chart
            )
        }

        let wrongDenomination = try fixture.entry(sale, currency: other, sequence: 20)
        await #expect(throws: InMemoryLedgerError.baseCurrencyMismatch(expected: catalogCurrency, actual: other)) {
            try await ledger.apply(wrongDenomination)
        }
        #expect(await ledger.snapshot() == before)
        try await ledger.checkIntegrity()
    }
}

struct DatasetA {
    enum Account: UInt8, CaseIterable {
        case assets, cashGroup, bank, wallet, equipment, card, loan, openingEquity, salary, meals, rent, groceries, interest

        var type: AccountType {
            switch self {
            case .assets, .cashGroup, .bank, .wallet, .equipment: .asset
            case .card, .loan: .liability
            case .openingEquity: .equity
            case .salary: .income
            case .meals, .rent, .groceries, .interest: .expense
            }
        }

        var cashFlow: PostingCashFlow? {
            switch self {
            case .card: PostingCashFlow(activity: .operating)
            case .loan: PostingCashFlow(activity: .financing)
            case .equipment: PostingCashFlow(activity: .investing)
            default: nil
            }
        }

        var parent: Self? {
            switch self {
            case .bank, .wallet: .cashGroup
            case .cashGroup, .equipment: .assets
            default: nil
            }
        }
    }

    struct Step {
        let sequence: UInt8
        let day: Int
        let lines: [(Account, PostingSide, Int64)]
        let expectedCash: Int64
    }

    static let activity: [Step] = [
        Step(sequence: 1, day: 5, lines: [(.bank, .debit, 80_000), (.salary, .credit, 80_000)], expectedCash: 19_000_000),
        Step(sequence: 2, day: 6, lines: [(.meals, .debit, 3_000), (.wallet, .credit, 3_000)], expectedCash: 18_700_000),
        Step(sequence: 3, day: 8, lines: [(.rent, .debit, 20_000), (.bank, .credit, 20_000)], expectedCash: 16_700_000),
        Step(sequence: 4, day: 10, lines: [(.wallet, .debit, 5_000), (.bank, .credit, 5_000)], expectedCash: 16_700_000),
        Step(sequence: 5, day: 12, lines: [(.equipment, .debit, 30_000), (.bank, .credit, 30_000)], expectedCash: 13_700_000),
        Step(sequence: 6, day: 15, lines: [(.bank, .debit, 50_000), (.loan, .credit, 50_000)], expectedCash: 18_700_000),
        Step(sequence: 7, day: 20, lines: [(.groceries, .debit, 4_000), (.card, .credit, 4_000)], expectedCash: 18_700_000),
        Step(sequence: 8, day: 25, lines: [(.card, .debit, 2_000), (.bank, .credit, 2_000)], expectedCash: 18_500_000),
        Step(sequence: 9, day: 28, lines: [(.loan, .debit, 5_000), (.interest, .debit, 500), (.bank, .credit, 5_500)], expectedCash: 17_950_000),
    ]

    let currency: Currency
    let ledgerID: LedgerID
    let chart: ChartOfAccounts
    private let book: UInt8

    init(currency: Currency) throws {
        let book: UInt8 = currency == .twd ? 1 : 2
        let ledgerID: LedgerID = Self.id(book, 0, 0)
        self.currency = currency
        self.book = book
        self.ledgerID = ledgerID
        self.chart = try ChartOfAccounts(ledgerID: ledgerID, accounts: Account.allCases.map { account in
            LedgerAccount(
                id: Self.id(book, 1, account.rawValue), ledgerID: ledgerID,
                classification: AccountClassification(type: account.type),
                role: account == .assets || account == .cashGroup ? .group : .posting,
                parentID: account.parent.map { Self.id(book, 1, $0.rawValue) },
                isCash: account == .bank || account == .wallet
            )
        })
    }

    func ledger() -> InMemoryLedger {
        InMemoryLedger(chart: chart, baseCurrency: currency)
    }

    func accountID(_ account: Account) -> AccountID { id(1, account.rawValue) }

    func opening() throws -> OpeningPositions {
        try OpeningPositions(
            id: id(2, 0), operationID: id(3, 0), effectiveDate: AccountingDate(year: 2025, month: 1, day: 1),
            positions: [
                OpeningPosition(postingID: id(4, 0), accountID: accountID(.bank), amount: Money(minorUnits: 10_000_000, currency: currency)),
                OpeningPosition(postingID: id(4, 1), accountID: accountID(.wallet), amount: Money(minorUnits: 1_000_000, currency: currency)),
            ],
            equityAccountID: accountID(.openingEquity), equityPostingID: id(4, 2)
        )
    }

    func entry(_ step: Step, currency: Currency? = nil, sequence: UInt8? = nil) throws -> JournalEntry {
        let currency = currency ?? self.currency
        let sequence = sequence ?? step.sequence
        let postings = try step.lines.enumerated().map { index, line in
            let (account, side, wholeUnits) = line
            let amount = try Money(exactMajorUnits: Decimal(wholeUnits), currency: currency)
            return try Posting(
                id: id(4, sequence * 4 + UInt8(index)), ledgerID: ledgerID, accountID: accountID(account), side: side,
                originalAmount: amount, baseAmount: amount, ledgerCurrency: currency, chart: chart,
                cashFlow: account.cashFlow
            )
        }
        return try JournalEntry(
            id: id(2, sequence), operationID: id(3, sequence), ledgerID: ledgerID,
            effectiveDate: AccountingDate(year: 2025, month: 1, day: step.day),
            baseCurrency: currency, postings: postings, chart: chart
        )
    }

    func id<Tag>(_ kind: UInt8, _ number: UInt8) -> EntityID<Tag> {
        Self.id(book, kind, number)
    }

    private static func id<Tag>(_ book: UInt8, _ kind: UInt8, _ number: UInt8) -> EntityID<Tag> {
        EntityID(rawValue: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, book, kind, number)))
    }
}
