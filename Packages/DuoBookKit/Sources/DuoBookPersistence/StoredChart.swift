import DuoBookApplication
import FinancialCore
import FinancialReporting
import Foundation
import LedgerDomain

struct StoredChart: Codable, Sendable {
    struct Account: Codable, Sendable {
        let id: AccountID
        let ledgerID: LedgerID
        let classification: AccountClassification
        let role: AccountRole
        let parentID: AccountID?
        let isCash: Bool
        let currency: Currency?

        init(_ account: LedgerAccount) {
            self.id = account.id
            self.ledgerID = account.ledgerID
            self.classification = account.classification
            self.role = account.role
            self.parentID = account.parentID
            self.isCash = account.isCash
            self.currency = account.currency
        }

        var domain: LedgerAccount {
            LedgerAccount(id: id, ledgerID: ledgerID, classification: classification, role: role,
                          parentID: parentID, isCash: isCash, currency: currency)
        }
    }

    struct Quote: Codable, Sendable {
        let date: AccountingDate
        let source: Currency
        let destination: Currency
        let rate: Decimal

        init(_ quote: FXQuote) {
            date = quote.date
            source = quote.rate.source
            destination = quote.rate.destination
            rate = quote.rate.destinationUnitsPerSourceUnit
        }

        func value(base: Currency) throws -> FXQuote {
            guard destination == base, Set([source, destination]) == Set([.usd, .twd]) else { throw FXError.unsupportedPair }
            return try FXQuote(date: date, rate: ExchangeRate(source: source, destination: destination, destinationUnitsPerSourceUnit: rate))
        }
    }

    let accounts: [Account]
    let names: [AccountID: String]?
    let quotes: [Quote]?
    let planning: WorkspacePlanning?
    var portability: LedgerPortability?

    init(_ chart: ChartOfAccounts, names: [AccountID: String] = [:], quotes: [Quote]? = nil, planning: WorkspacePlanning? = nil, portability: LedgerPortability? = nil) {
        // Build from the opposite order to preserve the deterministic rollup order on reopen.
        accounts = chart.accountsInRollupOrder.reversed().map(Account.init)
        self.names = names.isEmpty ? nil : names
        self.quotes = quotes
        self.planning = planning
        self.portability = portability
    }

    func chart(for ledgerID: LedgerID) throws -> ChartOfAccounts {
        try ChartOfAccounts(ledgerID: ledgerID, accounts: accounts.map(\.domain))
    }
}
