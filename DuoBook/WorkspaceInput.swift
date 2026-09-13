import FinancialCore
import Foundation
import LedgerDomain

enum GuidedEntryKind: String, CaseIterable, Identifiable {
    case expense = "Expense"
    case income = "Income"
    case transfer = "Transfer"

    var id: Self { self }
    var localizedName: String { String(localized: String.LocalizationValue(rawValue)) }
    var sourceLabel: String {
        switch self {
        case .expense: String(localized: "Paid from")
        case .income: String(localized: "Income account")
        case .transfer: String(localized: "From")
        }
    }

    var destinationLabel: String {
        switch self {
        case .expense: String(localized: "Expense account")
        case .income: String(localized: "Deposited to")
        case .transfer: String(localized: "To")
        }
    }

    func accepts(_ account: LedgerAccount, source: Bool) -> Bool {
        switch (self, source) {
        case (.expense, true): account.isCash || account.classification.type == .liability
        case (.expense, false): account.classification.type == .expense
        case (.income, true): account.classification.type == .income
        case (.income, false), (.transfer, _): account.isCash
        }
    }
}

struct CorrectionIdentity {
    let operationID = OperationID()
    let reversalID = JournalEntryID()
    let lineIDs: [PostingID]

    init(_ entry: LedgerDomain.JournalEntry) {
        lineIDs = entry.postings.map { _ in PostingID() }
    }
}

enum WorkspaceAmount {
    static func parse(_ text: String, currency: Currency, locale: Locale = .current) throws -> Money {
        let decimal = try decimal(text, maxWholeDigits: 19, maxFractionDigits: Int(currency.minorUnitExponent), locale: locale)
        return try Money(exactMajorUnits: decimal, currency: currency)
    }

    static func rate(_ text: String, locale: Locale = .current, allowZero: Bool = false) throws -> Decimal {
        let value = try decimal(text, maxWholeDigits: 19, maxFractionDigits: 18, locale: locale)
        guard value > 0 || (allowZero && value == 0) else { throw FXError.missingRate }
        return value
    }

    private static func decimal(_ text: String, maxWholeDigits: Int, maxFractionDigits: Int, locale: Locale) throws -> Decimal {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let separator = locale.decimalSeparator ?? "."
        let parts = value.components(separatedBy: separator)
        guard (1...2).contains(parts.count), parts.allSatisfy({ !$0.isEmpty }),
              parts.joined().utf8.allSatisfy({ (48...57).contains($0) }) else {
            throw WorkspaceError.invalidAmount
        }
        let whole = parts[0].drop(while: { $0 == "0" })
        let fraction = parts.count == 2 ? String(parts[1].reversed().drop(while: { $0 == "0" }).reversed()) : ""
        guard whole.count <= maxWholeDigits else { throw MoneyError.overflow }
        guard fraction.count <= maxFractionDigits else { throw MoneyError.unsupportedPrecision }
        let normalized = (whole.isEmpty ? "0" : String(whole)) + "." + (fraction.isEmpty ? "0" : fraction)
        guard let decimal = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")) else {
            throw WorkspaceError.invalidAmount
        }
        return decimal
    }
}

enum WorkspaceError: LocalizedError {
    case invalidAmount, invalidAccounts, incompleteEntry, ledgerUnavailable, writeInProgress, correctionDate

    var errorDescription: String? {
        switch self {
        case .invalidAmount: "Enter an amount using digits and your decimal separator."
        case .invalidAccounts: "Choose two eligible accounts for this transaction."
        case .incompleteEntry: "Set the date and complete each posting line before posting."
        case .ledgerUnavailable: "Open the local ledger before making changes."
        case .writeInProgress: "Wait for the current save to finish."
        case .correctionDate: "Use a correction date on or after the original transaction."
        }
    }
}

extension CashFlowActivity {
    var localizedTitle: String {
        switch self {
        case .operating: String(localized: "Operating")
        case .investing: String(localized: "Investing")
        case .financing: String(localized: "Financing")
        }
    }
}
