import DuoBookPersistence
import FinancialCore
import Foundation
import LedgerDomain
import SwiftData

@MainActor
enum PrototypeMigration {
    enum Failure: LocalizedError {
        case missingSource, unsupportedCurrency, invalidAccount, invalidPosting, ambiguousCashFlow

        var errorDescription: String? {
            switch self {
            case .missingSource: String(localized: "There is no prototype ledger to migrate.")
            case .unsupportedCurrency: String(localized: "This migration requires a USD prototype ledger with matching original and book amounts.")
            case .invalidAccount: String(localized: "The prototype contains an invalid or duplicate account.")
            case .invalidPosting: String(localized: "The prototype contains a missing, duplicate, or invalid posting.")
            case .ambiguousCashFlow: String(localized: "The prototype has a cash posting that requires a cash flow classification.")
            }
        }
    }

    struct History {
        let chart: ChartOfAccounts
        let names: [AccountID: String]
        let entries: [(entry: LedgerDomain.JournalEntry, sourceDate: Date)]
    }

    static func readOnlySource() throws -> ModelContainer {
        let schema = Schema([Account.self, LedgerTransaction.self, JournalEntry.self])
        let url = ModelConfiguration(schema: schema).url
        guard FileManager.default.fileExists(atPath: url.path) else { throw Failure.missingSource }
        return try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, url: url, allowsSave: false, cloudKitDatabase: .none)
        ])
    }

    static func history(in context: ModelContext, ledgerID: LedgerID, timeZone: TimeZone) throws -> History {
        let accounts = try context.fetch(FetchDescriptor<Account>())
        let transactions = try context.fetch(FetchDescriptor<LedgerTransaction>())
        let sourceLines = try context.fetch(FetchDescriptor<JournalEntry>())
        guard !accounts.isEmpty else { throw Failure.missingSource }

        var names: [AccountID: String] = [:]
        let mappedAccounts = try accounts.map { source in
            let id = AccountID(rawValue: source.id)
            guard source.currencyCode == Currency.usd.rawValue else { throw Failure.unsupportedCurrency }
            guard let type = LedgerDomain.AccountType(rawValue: source.typeRawValue.lowercased()),
                  !source.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  names.updateValue(source.name, forKey: id) == nil else { throw Failure.invalidAccount }
            return LedgerAccount(id: id, ledgerID: ledgerID, classification: .init(type: type),
                                 role: .posting, isCash: source.isCash)
        }
        let chart = try ChartOfAccounts(ledgerID: ledgerID, accounts: mappedAccounts)
        let ordered = transactions.sorted {
            $0.date == $1.date ? $0.id.uuidString < $1.id.uuidString : $0.date < $1.date
        }
        var seenLines: Set<UUID> = []
        var seenTransactions: Set<UUID> = []
        let entries = try ordered.map { source in
            guard source.baseCurrencyCode == Currency.usd.rawValue,
                  source.transactionCurrencyCode == Currency.usd.rawValue,
                  source.exchangeRateToBase == nil || source.exchangeRateToBase == 1 else {
                throw Failure.unsupportedCurrency
            }
            guard seenTransactions.insert(source.id).inserted else { throw Failure.invalidPosting }
            let isCashActivity = source.entries.contains { $0.account?.isCash == true }
            let lines = try source.entries.sorted { $0.id.uuidString < $1.id.uuidString }.map { line in
                guard let account = line.account, seenLines.insert(line.id).inserted,
                      let side = LedgerDomain.PostingSide(rawValue: line.sideRawValue) else { throw Failure.invalidPosting }
                guard line.amountMinorUnits == line.baseAmountMinorUnits else { throw Failure.unsupportedCurrency }
                let accountID = AccountID(rawValue: account.id)
                let mapped = try chart.postingAccount(accountID, in: ledgerID)
                let activity: PostingCashFlow?
                switch mapped.classification.type {
                case .asset where isCashActivity && !mapped.isCash, .liability where isCashActivity && !mapped.isCash:
                    throw Failure.ambiguousCashFlow
                case .equity where isCashActivity && !mapped.isCash:
                    activity = PostingCashFlow(activity: .financing)
                default:
                    activity = nil
                }
                let amount = Money(minorUnits: line.amountMinorUnits, currency: .usd)
                return try Posting(id: PostingID(rawValue: line.id), ledgerID: ledgerID, accountID: accountID, side: side,
                                   originalAmount: amount, baseAmount: amount, ledgerCurrency: .usd,
                                   chart: chart, cashFlow: activity)
            }
            let entry = try LedgerDomain.JournalEntry(
                id: JournalEntryID(rawValue: source.id), operationID: OperationID(rawValue: source.id), ledgerID: ledgerID,
                effectiveDate: AccountingDate(instant: source.date, ledgerTimeZone: timeZone), baseCurrency: .usd,
                memo: source.memo, postings: lines, chart: chart
            )
            return (entry: entry, sourceDate: source.date)
        }
        guard seenLines.count == sourceLines.count, seenLines == Set(sourceLines.map(\.id)) else {
            throw Failure.invalidPosting
        }
        return History(chart: chart, names: names, entries: entries)
    }
}
