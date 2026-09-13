import FinancialCore
import Foundation
import SwiftData

// Keep the prototype picker limited to its existing currencies.
enum CurrencyCode: String, CaseIterable, Identifiable {
    case usd = "USD"
    case twd = "TWD"
    case jpy = "JPY"
    case eur = "EUR"
    case gbp = "GBP"

    static let baseCode = "USD"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .usd: return String(localized: "USD - US Dollar")
        case .twd: return String(localized: "TWD - Taiwan Dollar")
        case .jpy: return String(localized: "JPY - Japanese Yen")
        case .eur: return String(localized: "EUR - Euro")
        case .gbp: return String(localized: "GBP - British Pound")
        }
    }

    var minorUnitScale: Int {
        Self.minorUnitScale(for: rawValue)
    }

    static func minorUnitScale(for currencyCode: String) -> Int {
        // Preserve the prototype's fallback for existing unsupported codes.
        FinancialCore.Currency(rawValue: currencyCode)?.minorUnitExponent ?? 2
    }
}

enum PostingSide: String, Codable {
    case debit
    case credit
}

enum AccountType: String, Equatable, Codable, CaseIterable, Identifiable {
    case asset = "asset"
    case liability = "liability"
    case equity = "equity"
    case income = "income"
    case expense = "expense"

    var id: String { self.rawValue }

    var displayName: String {
        switch self {
        case .asset: String(localized: "Asset")
        case .liability: String(localized: "Liability")
        case .equity: String(localized: "Equity")
        case .income: String(localized: "Income")
        case .expense: String(localized: "Expense")
        }
    }

    var isBalanceSheetAccount: Bool {
        switch self {
        case .asset, .liability, .equity: true
        case .income, .expense: false
        }
    }

    var normalSide: PostingSide {
        switch self {
        case .asset, .expense:
            return .debit
        case .liability, .equity, .income:
            return .credit
        }
    }
}

enum LedgerError: Error, Equatable {
    case nonpositiveAmount
    case tooFewAccounts
    case amountOverflow
    case unbalancedEntry
    case unknownAccount(UUID)
    case duplicateAccount(UUID)
    case duplicateEntry(UUID)
    case entryBeforeOpening
    case invalidOpeningBalance
    case invalidCashFlowTreatment
}

enum TransactionKind {
    case income
    case expense
    case transfer
}

func description(for kind: TransactionKind) -> String {
    switch kind {
    case .income:
        String(localized: "Money entering an account")
    case .expense:
        String(localized: "Money leaving an account")
    case .transfer:
        String(localized: "Money moving between accounts")
    }
}

@Model
final class Account: Identifiable {
    @Attribute(.unique) var id: UUID
    var name: String
    var typeRawValue: String
    var currencyCode: String
    var colorName: String = "blue"
    var isCash: Bool = false

    init(
        id: UUID = UUID(),
        name: String,
        type: AccountType,
        colorName: String = "blue",
        currencyCode: String = CurrencyCode.baseCode,
        isCash: Bool = false
    ) {
        self.id = id
        self.name = name
        self.typeRawValue = type.rawValue
        self.currencyCode = currencyCode
        self.colorName = colorName
        self.isCash = isCash
    }

    var type: AccountType {
        // Older stores used title-case values such as "Liability".
        get { AccountType(rawValue: typeRawValue.lowercased()) ?? .asset }
        set { typeRawValue = newValue.rawValue }
    }
}

@Model
final class JournalEntry {
    @Attribute(.unique) var id: UUID
    var sideRawValue: String
    var amountMinorUnits: Int64
    var baseAmountMinorUnits: Int64
    var account: Account?

    init(
        id: UUID = UUID(),
        account: Account,
        side: PostingSide,
        amountMinorUnits: Int64,
        baseAmountMinorUnits: Int64? = nil
    ) {
        self.id = id
        self.sideRawValue = side.rawValue
        self.amountMinorUnits = amountMinorUnits
        self.baseAmountMinorUnits = baseAmountMinorUnits ?? amountMinorUnits
        self.account = account
    }

    var side: PostingSide {
        get { PostingSide(rawValue: sideRawValue) ?? .debit }
        set { sideRawValue = newValue.rawValue }
    }

    var currencyCode: String {
        account?.currencyCode ?? CurrencyCode.baseCode
    }

    var amount: Decimal {
        Decimal.minorUnits(amountMinorUnits, currencyCode: currencyCode)
    }

    var baseAmount: Decimal {
        Decimal.minorUnits(
            baseAmountMinorUnits,
            currencyCode: CurrencyCode.baseCode
        )
    }
}

@Model
final class LedgerTransaction {
    @Attribute(.unique) var id: UUID
    var date: Date
    var memo: String
    var baseCurrencyCode: String
    var transactionCurrencyCode: String
    var exchangeRateToBase: Decimal?

    @Relationship(deleteRule: .cascade)
    var entries: [JournalEntry]

    init(
        id: UUID = UUID(),
        date: Date = .now,
        memo: String,
        baseCurrencyCode: String = CurrencyCode.baseCode,
        transactionCurrencyCode: String = CurrencyCode.baseCode,
        exchangeRateToBase: Decimal? = nil,
        entries: [JournalEntry]
    ) {
        self.id = id
        self.date = date
        self.memo = memo
        self.baseCurrencyCode = baseCurrencyCode
        self.transactionCurrencyCode = transactionCurrencyCode
        self.exchangeRateToBase = exchangeRateToBase
        self.entries = entries
    }

    var debitMinorUnits: Int64 {
        entries
            .filter { $0.side == .debit }
            .map(\.baseAmountMinorUnits)
            .reduce(0, +)
    }

    var creditMinorUnits: Int64 {
        entries
            .filter { $0.side == .credit }
            .map(\.baseAmountMinorUnits)
            .reduce(0, +)
    }

    var debits: Decimal {
        Decimal.minorUnits(debitMinorUnits, currencyCode: baseCurrencyCode)
    }

    var credits: Decimal {
        Decimal.minorUnits(creditMinorUnits, currencyCode: baseCurrencyCode)
    }

    var isBalanced: Bool {
        debitMinorUnits == creditMinorUnits
    }
}

struct AccountingSnapshot {
    var baseCurrencyCode = CurrencyCode.baseCode
    var assetsMinorUnits: Int64
    var liabilitiesMinorUnits: Int64
    var equityMinorUnits: Int64
    var incomeMinorUnits: Int64
    var expensesMinorUnits: Int64

    var assets: Decimal {
        Decimal.minorUnits(assetsMinorUnits, currencyCode: baseCurrencyCode)
    }

    var liabilities: Decimal {
        Decimal.minorUnits(
            liabilitiesMinorUnits,
            currencyCode: baseCurrencyCode
        )
    }

    var equity: Decimal {
        Decimal.minorUnits(equityMinorUnits, currencyCode: baseCurrencyCode)
    }

    var income: Decimal {
        Decimal.minorUnits(incomeMinorUnits, currencyCode: baseCurrencyCode)
    }

    var expenses: Decimal {
        Decimal.minorUnits(expensesMinorUnits, currencyCode: baseCurrencyCode)
    }

    var retainedEarningsMinorUnits: Int64 {
        incomeMinorUnits - expensesMinorUnits
    }

    var expandedRightSideMinorUnits: Int64 {
        liabilitiesMinorUnits + equityMinorUnits + retainedEarningsMinorUnits
    }

    var retainedEarnings: Decimal {
        Decimal.minorUnits(
            retainedEarningsMinorUnits,
            currencyCode: baseCurrencyCode
        )
    }

    var expandedRightSide: Decimal {
        Decimal.minorUnits(
            expandedRightSideMinorUnits,
            currencyCode: baseCurrencyCode
        )
    }

    var isBalanced: Bool {
        assetsMinorUnits == expandedRightSideMinorUnits
    }
}
