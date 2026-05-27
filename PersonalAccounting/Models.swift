import Foundation
import SwiftData

enum AppCurrency: String, CaseIterable, Identifiable {
    case usd = "USD"
    case twd = "TWD"
    case jpy = "JPY"
    case eur = "EUR"
    case gbp = "GBP"

    static let baseCode = "USD"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .usd: return "USD - US Dollar"
        case .twd: return "TWD - Taiwan Dollar"
        case .jpy: return "JPY - Japanese Yen"
        case .eur: return "EUR - Euro"
        case .gbp: return "GBP - British Pound"
        }
    }

    var minorUnitScale: Int {
        switch self {
        case .jpy: return 0
        case .usd, .twd, .eur, .gbp: return 2
        }
    }

    static func minorUnitScale(for currencyCode: String) -> Int {
        AppCurrency(rawValue: currencyCode)?.minorUnitScale ?? 2
    }
}

enum AccountType: String, Codable, CaseIterable, Identifiable {
    case asset = "Asset"
    case liability = "Liability"
    case equity = "Equity"
    case income = "Income"
    case expense = "Expense"

    var id: String { rawValue }

    var normalSide: EntrySide {
        switch self {
        case .asset, .expense:
            return .debit
        case .liability, .equity, .income:
            return .credit
        }
    }
}

enum EntrySide: String, Codable {
    case debit
    case credit
}

@Model
final class Account {
    @Attribute(.unique) var id: UUID
    var name: String
    var typeRawValue: String
    var colorName: String
    var currencyCode: String

    init(id: UUID = UUID(), name: String, type: AccountType, colorName: String, currencyCode: String = AppCurrency.baseCode) {
        self.id = id
        self.name = name
        self.typeRawValue = type.rawValue
        self.colorName = colorName
        self.currencyCode = currencyCode
    }

    var type: AccountType {
        get { AccountType(rawValue: typeRawValue) ?? .asset }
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
        side: EntrySide,
        amountMinorUnits: Int64,
        baseAmountMinorUnits: Int64? = nil
    ) {
        self.id = id
        self.sideRawValue = side.rawValue
        self.amountMinorUnits = amountMinorUnits
        self.baseAmountMinorUnits = baseAmountMinorUnits ?? amountMinorUnits
        self.account = account
    }

    var side: EntrySide {
        get { EntrySide(rawValue: sideRawValue) ?? .debit }
        set { sideRawValue = newValue.rawValue }
    }

    var currencyCode: String {
        account?.currencyCode ?? AppCurrency.baseCode
    }

    var amount: Decimal {
        Decimal.minorUnits(amountMinorUnits, currencyCode: currencyCode)
    }

    var baseAmount: Decimal {
        Decimal.minorUnits(baseAmountMinorUnits, currencyCode: AppCurrency.baseCode)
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
        baseCurrencyCode: String = AppCurrency.baseCode,
        transactionCurrencyCode: String = AppCurrency.baseCode,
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
    var baseCurrencyCode = AppCurrency.baseCode
    var assetsMinorUnits: Int64
    var liabilitiesMinorUnits: Int64
    var equityMinorUnits: Int64
    var incomeMinorUnits: Int64
    var expensesMinorUnits: Int64

    var assets: Decimal {
        Decimal.minorUnits(assetsMinorUnits, currencyCode: baseCurrencyCode)
    }

    var liabilities: Decimal {
        Decimal.minorUnits(liabilitiesMinorUnits, currencyCode: baseCurrencyCode)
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
        Decimal.minorUnits(retainedEarningsMinorUnits, currencyCode: baseCurrencyCode)
    }

    var expandedRightSide: Decimal {
        Decimal.minorUnits(expandedRightSideMinorUnits, currencyCode: baseCurrencyCode)
    }

    var isBalanced: Bool {
        assetsMinorUnits == expandedRightSideMinorUnits
    }
}
