import Foundation
import Testing
@testable import DuoBook

@Suite("複式記帳 V1")
struct FinanceLedgerV1Tests {
    private enum Account: CaseIterable {
        case bank, wallet, equipment, card, loan, openingEquity, salary, food

        var kind: AccountKind {
            switch self {
            case .bank, .wallet: .asset(isCash: true)
            case .equipment: .asset(isCash: false)
            case .card, .loan: .liability
            case .openingEquity: .equity
            case .salary: .income
            case .food: .expense
            }
        }
    }

    private typealias Line = (Account, PostingSide, Int64)

    private struct Fixture {
        let opening = Date(timeIntervalSince1970: 1_735_689_600)
        let accounts = Dictionary(uniqueKeysWithValues: Account.allCases.map {
            ($0, LedgerAccount(name: String(describing: $0), kind: $0.kind))
        })

        func account(_ key: Account) throws -> LedgerAccount {
            try #require(accounts[key])
        }

        func ledger() throws -> Ledger {
            var ledger = Ledger(currency: .twd, openingDate: opening)
            for account in accounts.values {
                try ledger.addAccount(account)
            }
            return ledger
        }

        func entry(_ day: Int, _ memo: String, _ purpose: EntryPurpose,
                   _ lines: [Line]) throws -> JournalEntry {
            let postings = try lines.map { key, side, amount in
                try Posting(accountID: account(key).id, side: side, minorUnits: amount)
            }
            return try JournalEntry(
                effectiveAt: date(day),
                memo: memo,
                purpose: purpose,
                postings: postings
            )
        }

        func date(_ day: Int) -> Date {
            opening.addingTimeInterval(TimeInterval((day - 1) * 86_400))
        }

        func compound() throws -> JournalEntry {
            try entry(8, "餐費混合付款", .activity(cashFlow: .operating),
                      [(.food, .debit, 2_000), (.bank, .credit, 1_234), (.card, .credit, 766)])
        }

        func baseline() throws -> [JournalEntry] {
            try [
                entry(1, "期初", .openingBalance,
                      [(.bank, .debit, 100_000), (.openingEquity, .credit, 100_000)]),
                entry(2, "薪資", .activity(cashFlow: .operating),
                      [(.bank, .debit, 30_000), (.salary, .credit, 30_000)]),
                entry(3, "現付餐費", .activity(cashFlow: .operating),
                      [(.food, .debit, 5_000), (.bank, .credit, 5_000)]),
                entry(4, "設備", .activity(cashFlow: .investing),
                      [(.equipment, .debit, 20_000), (.bank, .credit, 20_000)]),
                entry(5, "借款", .activity(cashFlow: .financing),
                      [(.bank, .debit, 40_000), (.loan, .credit, 40_000)]),
                entry(6, "內部轉帳", .activity(cashFlow: nil),
                      [(.wallet, .debit, 10_000), (.bank, .credit, 10_000)]),
                entry(7, "刷卡", .activity(cashFlow: nil),
                      [(.food, .debit, 3_000), (.card, .credit, 3_000)])
            ]
        }
    }

    // 借方為正、貸方為負。僅供這組小額測資直接對帳。
    private func movements(_ ledger: Ledger) -> [UUID: Int64] {
        ledger.entries.values.flatMap(\.postings).reduce(into: [:]) { result, posting in
            let signed = posting.side == .debit ? posting.minorUnits : -posting.minorUnits
            result[posting.accountID, default: 0] += signed
        }
    }

    @Test("D01–D07 基準與 D08 複合分錄", arguments: [false, true])
    func baselineAndCompoundEntry(includesCompound: Bool) throws {
        let f = Fixture()
        var ledger = try f.ledger()
        var entries = try f.baseline()
        if includesCompound { entries.append(try f.compound()) }

        for entry in entries {
            try ledger.post(entry)
            let posted = try #require(ledger.entries[entry.id])
            #expect(posted.postings.count == entry.postings.count)
            #expect(total(posted.postings, on: .debit) == total(posted.postings, on: .credit))
        }

        let expected: [Account: Int64] = [
            .bank: includesCompound ? 133_766 : 135_000,
            .wallet: 10_000, .equipment: 20_000,
            .card: includesCompound ? -3_766 : -3_000,
            .loan: -40_000, .openingEquity: -100_000, .salary: -30_000,
            .food: includesCompound ? 10_000 : 8_000
        ]
        let balances = movements(ledger)
        for (key, balance) in expected {
            let id = try f.account(key).id
            #expect(balances[id] == balance, "\(key)")
        }

        let postings = ledger.entries.values.flatMap(\.postings)
        let turnover: Int64 = includesCompound ? 210_000 : 208_000
        #expect(total(postings, on: .debit) == turnover)
        #expect(total(postings, on: .credit) == turnover)
        let trialBalance: Int64 = includesCompound ? 173_766 : 173_000
        #expect(balances.values.filter { $0 > 0 }.reduce(0, +) == trialBalance)
        #expect(-balances.values.filter { $0 < 0 }.reduce(0, +) == trialBalance)
        #expect(Set(ledger.entries.keys) == Set(entries.map(\.id)))
    }

    @Test("D06 現金互轉維持總現金與各類現金流")
    func cashTransfer() throws {
        let f = Fixture()
        var ledger = try f.ledger()
        let baseline = try f.baseline()
        for entry in baseline.prefix(5) { try ledger.post(entry) }
        let bank = try f.account(.bank).id
        let wallet = try f.account(.wallet).id
        let before = movements(ledger)
        let beforeReports = referenceReports(ledger, from: f.date(1), through: f.date(6))

        let transfer = try #require(baseline.dropFirst(5).first)
        try ledger.post(transfer)
        let posted = try #require(ledger.entries[transfer.id])
        guard case .activity(cashFlow: nil) = posted.purpose else {
            Issue.record("現金互轉的現金流分類應為 nil")
            return
        }
        #expect(total(posted.postings, on: .debit) == 10_000)
        #expect(total(posted.postings, on: .credit) == 10_000)
        let after = movements(ledger)
        #expect(before[bank] == 145_000)
        #expect(before[wallet, default: 0] == 0)
        #expect(after[bank] == 135_000)
        #expect(after[wallet] == 10_000)
        #expect(after[bank, default: 0] + after[wallet, default: 0] == 145_000)
        #expect(referenceReports(ledger, from: f.date(1), through: f.date(6)) == beforeReports)
    }

    private func total(_ postings: [Posting], on side: PostingSide) -> Int64 {
        postings.filter { $0.side == side }.map(\.minorUnits).reduce(0, +)
    }

    @Test func testInvalidPostingAmountsAndEntryConstruction() throws {
        let f = Fixture()
        let bankID = try f.account(.bank).id
        for amount: Int64 in [0, -1] {
            #expect(throws: LedgerError.nonpositiveAmount) {
                try Posting(accountID: bankID, side: .debit, minorUnits: amount)
            }
        }

        let cases: [([Line], LedgerError)] = [
            ([], .tooFewAccounts),
            ([(.bank, .debit, 100), (.bank, .credit, 100)], .tooFewAccounts),
            ([(.bank, .debit, 100), (.salary, .credit, 99)], .unbalancedEntry),
            ([(.bank, .debit, .max), (.wallet, .debit, 1),
              (.salary, .credit, .max)], .amountOverflow),
            ([(.bank, .debit, .max), (.salary, .credit, .max),
              (.loan, .credit, 1)], .amountOverflow)
        ]
        for (lines, error) in cases {
            #expect(throws: error) {
                try f.entry(2, "異常分錄", .activity(cashFlow: nil), lines)
            }
        }

        var ledger = try f.ledger()
        let atLimit = try f.entry(2, "上限", .activity(cashFlow: .operating),
                                  [(.bank, .debit, .max), (.salary, .credit, .max)])
        try ledger.post(atLimit)
        #expect(ledger.entries.count == 1)
    }

    @Test func testRejectedPostsLeaveLedgerIntact() throws {
        let f = Fixture()
        var ledger = try f.ledger()
        let entries = try f.baseline()
        for entry in entries { try ledger.post(entry) }
        let before = movements(ledger)
        let accountIDs = Set(ledger.accounts.keys)
        let entryIDs = Set(ledger.entries.keys)
        let replay = try #require(entries.first)
        let missing = LedgerAccount(name: "未登錄", kind: .income)
        let bankID = try f.account(.bank).id
        let unknown = try JournalEntry(
            effectiveAt: f.opening, memo: "未知科目", purpose: .activity(cashFlow: .operating),
            postings: [
                Posting(accountID: bankID, side: .debit, minorUnits: 100),
                Posting(accountID: missing.id, side: .credit, minorUnits: 100)
            ]
        )
        let cashIncome: [Line] = [(.bank, .debit, 100), (.salary, .credit, 100)]
        let cases: [(JournalEntry, LedgerError)] = try [
            (replay, .duplicateEntry(replay.id)),
            (unknown, .unknownAccount(missing.id)),
            (f.entry(0, "開帳前", .activity(cashFlow: .operating), cashIncome), .entryBeforeOpening),
            (f.entry(2, "期初過晚", .openingBalance,
                     [(.bank, .debit, 100), (.openingEquity, .credit, 100)]), .invalidOpeningBalance),
            (f.entry(1, "期初含收入", .openingBalance, cashIncome), .invalidOpeningBalance),
            (f.entry(2, "分類缺漏", .activity(cashFlow: nil), cashIncome), .invalidCashFlowTreatment),
            (f.entry(2, "互轉帶分類", .activity(cashFlow: .operating),
                     [(.wallet, .debit, 100), (.bank, .credit, 100)]), .invalidCashFlowTreatment),
            (f.entry(2, "刷卡帶分類", .activity(cashFlow: .operating),
                     [(.food, .debit, 100), (.card, .credit, 100)]), .invalidCashFlowTreatment),
            (f.entry(2, "混合交易現金淨額為零", .activity(cashFlow: .operating),
                     [(.bank, .debit, 100), (.wallet, .credit, 100),
                      (.food, .debit, 100), (.card, .credit, 100)]), .invalidCashFlowTreatment)
        ]
        let originalReports = referenceReports(ledger, from: f.date(1), through: f.date(7))
        for (entry, error) in cases {
            #expect(throws: error) {
                try ledger.post(entry)
            }
            #expect(referenceReports(ledger, from: f.date(1), through: f.date(7)) == originalReports)
            #expect(Set(ledger.entries.keys) == entryIDs)
            #expect(Set(ledger.accounts.keys) == accountIDs)
            #expect(movements(ledger) == before)
        }
        #expect(throws: LedgerError.duplicateAccount(bankID)) {
            try ledger.addAccount(try f.account(.bank))
        }
        #expect(Set(ledger.accounts.keys) == accountIDs)
        #expect(Set(ledger.entries.keys) == entryIDs)
        #expect(movements(ledger) == before)
        #expect(referenceReports(ledger, from: f.date(1), through: f.date(7)) == originalReports)
    }
}

extension FinanceLedgerV1Tests {
    fileprivate struct BalanceSheet: Equatable {
        var cash: Int64 = 0
        var equipment: Int64 = 0
        var liabilities: Int64 = 0
        var openingEquity: Int64 = 0
        var cumulativeProfit: Int64 = 0
        var assets: Int64 = 0
        var equity: Int64 = 0
    }

    fileprivate struct IncomeStatement: Equatable {
        var income: Int64 = 0
        var expenses: Int64 = 0
        var netIncome: Int64 = 0
    }

    fileprivate struct CashFlowStatement: Equatable {
        var beginningCash: Int64 = 0
        var openingAdjustment: Int64 = 0
        var operating: Int64 = 0
        var investing: Int64 = 0
        var financing: Int64 = 0
        var activityChange: Int64 = 0
        var endingCash: Int64 = 0
    }

    fileprivate struct Reports: Equatable {
        let balanceSheet: BalanceSheet
        let incomeStatement: IncomeStatement
        let cashFlowStatement: CashFlowStatement
    }

    fileprivate enum ReportScenario: String, CaseIterable {
        case baseline, compound, partialPeriod, empty

        fileprivate var days: ClosedRange<Int> {
            switch self {
            case .baseline: 1...7
            case .compound: 1...8
            case .partialPeriod, .empty: 4...7
            }
        }

        fileprivate var expected: Reports {
            switch self {
            case .baseline:
                Reports(
                    balanceSheet: .init(cash: 145_000, equipment: 20_000, liabilities: 43_000,
                                        openingEquity: 100_000, cumulativeProfit: 22_000,
                                        assets: 165_000, equity: 122_000),
                    incomeStatement: .init(income: 30_000, expenses: 8_000, netIncome: 22_000),
                    cashFlowStatement: .init(openingAdjustment: 100_000,
                                             operating: 25_000, investing: -20_000, financing: 40_000,
                                             activityChange: 45_000, endingCash: 145_000)
                )
            case .compound:
                Reports(
                    balanceSheet: .init(cash: 143_766, equipment: 20_000, liabilities: 43_766,
                                        openingEquity: 100_000, cumulativeProfit: 20_000,
                                        assets: 163_766, equity: 120_000),
                    incomeStatement: .init(income: 30_000, expenses: 10_000, netIncome: 20_000),
                    cashFlowStatement: .init(openingAdjustment: 100_000,
                                             operating: 23_766, investing: -20_000, financing: 40_000,
                                             activityChange: 43_766, endingCash: 143_766)
                )
            case .partialPeriod:
                Reports(
                    balanceSheet: .init(cash: 145_000, equipment: 20_000, liabilities: 43_000,
                                        openingEquity: 100_000, cumulativeProfit: 22_000,
                                        assets: 165_000, equity: 122_000),
                    incomeStatement: .init(expenses: 3_000, netIncome: -3_000),
                    cashFlowStatement: .init(beginningCash: 125_000, investing: -20_000,
                                             financing: 40_000, activityChange: 20_000,
                                             endingCash: 145_000)
                )
            case .empty:
                Reports(balanceSheet: .init(), incomeStatement: .init(), cashFlowStatement: .init())
            }
        }

        fileprivate var priorProfit: Int64 { self == .partialPeriod ? 25_000 : 0 }

        // 本組測資只有信用卡應付款構成損益與營業現金流的差異。
        fileprivate var increaseInCardPayable: Int64 {
            switch self {
            case .baseline, .partialPeriod: 3_000
            case .compound: 3_766
            case .empty: 0
            }
        }
    }

    @Test("三張報表預期值與勾稽", arguments: ReportScenario.allCases)
    fileprivate func reportReconciliation(scenario: ReportScenario) throws {
        let f = Fixture()
        var ledger = try f.ledger()
        if scenario != .empty {
            for entry in try f.baseline() { try ledger.post(entry) }
        }
        if scenario == .compound || scenario == .partialPeriod {
            try ledger.post(f.compound())
        }

        // 接上正式報表 API 時，只替換這個呼叫並映射其實際欄位。
        let actual = referenceReports(
            ledger, from: f.date(scenario.days.lowerBound), through: f.date(scenario.days.upperBound)
        )
        let balance = actual.balanceSheet
        let income = actual.incomeStatement
        let cashFlow = actual.cashFlowStatement
        #expect(balance == scenario.expected.balanceSheet)
        #expect(income == scenario.expected.incomeStatement)
        #expect(cashFlow == scenario.expected.cashFlowStatement)

        #expect(balance.assets == balance.liabilities + balance.equity)
        #expect(balance.equity == balance.openingEquity + balance.cumulativeProfit)
        #expect(balance.cumulativeProfit == scenario.priorProfit + income.netIncome)
        #expect(income.netIncome == income.income - income.expenses)
        #expect(cashFlow.activityChange == cashFlow.operating + cashFlow.investing + cashFlow.financing)
        #expect(cashFlow.endingCash == cashFlow.beginningCash + cashFlow.openingAdjustment + cashFlow.activityChange)
        #expect(cashFlow.endingCash == balance.cash)
        #expect(cashFlow.operating == income.netIncome + scenario.increaseInCardPayable)
    }

    // 測試端只以 D01–D08 小額資料試算。區間採規格的固定時點，含起訖。
    private func referenceReports(_ ledger: Ledger, from start: Date, through end: Date) -> Reports {
        var balance = BalanceSheet()
        var income = IncomeStatement()
        var cashFlow = CashFlowStatement()

        for entry in ledger.entries.values where entry.effectiveAt <= end {
            let inPeriod = entry.effectiveAt >= start
            var cashMovement: Int64 = 0
            for posting in entry.postings {
                guard let kind = ledger.accounts[posting.accountID]?.kind else {
                    Issue.record("已過帳明細缺少科目 \(posting.accountID)")
                    continue
                }
                let debitNet = posting.side == .debit ? posting.minorUnits : -posting.minorUnits
                switch kind {
                case .asset(isCash: true):
                    balance.cash += debitNet
                    cashMovement += debitNet
                case .asset(isCash: false):
                    balance.equipment += debitNet
                case .liability:
                    balance.liabilities -= debitNet
                case .equity:
                    balance.openingEquity -= debitNet
                case .income:
                    balance.cumulativeProfit -= debitNet
                    if inPeriod { income.income -= debitNet }
                case .expense:
                    balance.cumulativeProfit -= debitNet
                    if inPeriod { income.expenses += debitNet }
                }
            }

            if inPeriod {
                switch entry.purpose {
                case .openingBalance: cashFlow.openingAdjustment += cashMovement
                case .activity(.operating): cashFlow.operating += cashMovement
                case .activity(.investing): cashFlow.investing += cashMovement
                case .activity(.financing): cashFlow.financing += cashMovement
                case .activity(nil): break
                }
            } else {
                cashFlow.beginningCash += cashMovement
            }
            cashFlow.endingCash += cashMovement
        }

        balance.assets = balance.cash + balance.equipment
        balance.equity = balance.openingEquity + balance.cumulativeProfit
        income.netIncome = income.income - income.expenses
        cashFlow.activityChange = cashFlow.operating + cashFlow.investing + cashFlow.financing
        return Reports(balanceSheet: balance, incomeStatement: income, cashFlowStatement: cashFlow)
    }
}
