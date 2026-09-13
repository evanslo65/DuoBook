import FinancialCore
import FinancialReporting
import Foundation

/// A point-in-time report export built from the same statement APIs as the workspace.
public struct LedgerReportExport: Codable, Equatable, Sendable {
    public struct Section: Codable, Equatable, Sendable {
        public struct Line: Codable, Equatable, Sendable {
            public let label: String
            public let accountID: AccountID?
            public let amount: Money
        }

        public let name: String
        public let lines: [Line]
    }

    public let period: AccountingPeriod
    public let journalRevision: UInt64
    public let sections: [Section]

    public init(book: LedgerBook, period: AccountingPeriod, localize: (String) -> String = { $0 }) throws {
        self.period = period
        journalRevision = book.snapshot.revision
        let reports = try LedgerReports(snapshot: book.snapshot, chart: book.chart,
                                        presentation: ReportPresentation(creditCards: Set(book.planning.cards.map(\.account))),
                                        fxQuotes: book.fxQuotes)
        let balance = try reports.balanceSheet(through: period.end)
        let income = try reports.incomeStatement(in: period)
        let cash = try reports.cashFlowStatement(in: period, fxQuotes: [])
        let trial = try reports.trialBalance(through: period.end)

        func line(_ name: String, _ amount: Money, accountID: AccountID? = nil) -> Section.Line {
            Section.Line(label: localize(name), accountID: accountID, amount: amount)
        }

        let cashLines = [("Operating", cash.operating), ("Investing", cash.investing), ("Financing", cash.financing)].flatMap { name, section in
            [line("\(name) receipts", section.receipts), line("\(name) payments", section.payments), line("\(name) net", section.net)]
        }
        let trialLines = trial.rows.flatMap { row in
            let name = book.accountNames[row.accountID] ?? row.accountID.rawValue.uuidString
            return [Section.Line(label: "\(name) · \(localize("debit"))", accountID: row.accountID, amount: row.debit),
                    Section.Line(label: "\(name) · \(localize("credit"))", accountID: row.accountID, amount: row.credit)]
        }
        sections = [
            Section(name: localize("Balance Sheet"), lines: [
                line("Assets", balance.assets), line("Liabilities", balance.liabilities), line("Equity", balance.equity),
                line("Posted equity", balance.postedEquity), line("Prior earnings", balance.priorEarnings), line("Current earnings", balance.currentEarnings)
            ]),
            Section(name: localize("Income Statement"), lines: [
                line("Income", income.income), line("Expenses", income.expenses), line("Net income", income.netIncome)
            ]),
            Section(name: localize("Cash Flow Statement"), lines: [line("Beginning cash", cash.beginningCash)] + cashLines + [
                line("Currency effect", cash.currencyEffect), line("Ending cash", cash.endingCash)
            ]),
            Section(name: localize("Trial Balance"), lines: trialLines + [
                line("Total debits", trial.totalDebits), line("Total credits", trial.totalCredits)
            ])
        ]
    }

    public func json() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(self)
    }

    public func csv() -> Data {
        var records = ["Start,End,Journal Revision,Statement,Line,Account ID,Amount,Currency"]
        for section in sections {
            for line in section.lines {
                records.append([
                    Self.isoDay(period.start), Self.isoDay(period.end), String(journalRevision), LedgerCSV.text(section.name),
                    LedgerCSV.text(line.label), line.accountID?.rawValue.uuidString ?? "", LedgerCSV.amount(line.amount), line.amount.currency.rawValue
                ].joined(separator: ","))
            }
        }
        return Data((records.joined(separator: "\r\n") + "\r\n").utf8)
    }

    static func isoDay(_ day: AccountingDate) -> String {
        "\(String(10_000 + day.year).suffix(4))-\(String(100 + day.month).suffix(2))-\(String(100 + day.day).suffix(2))"
    }
}
