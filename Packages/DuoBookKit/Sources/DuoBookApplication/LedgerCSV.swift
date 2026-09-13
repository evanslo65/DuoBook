import FinancialCore
import Foundation
import LedgerDomain

/// A locale-independent, posting-per-row export for spreadsheet use.
public enum LedgerCSV {
    public static func postings(in book: LedgerBook) -> String {
        var rows = ["Date,Entry ID,Operation ID,Kind,Linked Entry ID,Posting ID,Account ID,Account,Side,Original Amount,Original Currency,Base Amount,Base Currency,Cash Flow Activity,Cash Portion Minor Units,Memo"]
        for entry in book.snapshot.entries {
            let dateLabel = LedgerReportExport.isoDay(entry.effectiveDate)
            let kind: String
            let linked: String
            switch entry.kind {
            case .opening: (kind, linked) = ("opening", "")
            case .activity: (kind, linked) = ("activity", "")
            case .reversal(let original): (kind, linked) = ("reversal", original.rawValue.uuidString)
            case .replacement(let original): (kind, linked) = ("replacement", original.rawValue.uuidString)
            }
            for posting in entry.postings {
                let accountID = posting.accountID.rawValue.uuidString
                rows.append([
                    dateLabel, entry.id.rawValue.uuidString, entry.operationID.rawValue.uuidString, kind, linked,
                    posting.id.rawValue.uuidString, accountID, text(book.accountNames[posting.accountID] ?? accountID),
                    posting.side.rawValue, amount(posting.originalAmount), posting.originalAmount.currency.rawValue,
                    amount(posting.baseAmount), posting.baseAmount.currency.rawValue,
                    posting.cashFlow?.activity.rawValue ?? "", posting.cashFlow?.cashMinorUnits.map(String.init) ?? "",
                    text(entry.memo)
                ].joined(separator: ","))
            }
        }
        return rows.joined(separator: "\r\n") + "\r\n"
    }

    static func text(_ value: String) -> String {
        let leading = value.trimmingCharacters(in: .whitespacesAndNewlines).first
        let needsPrefix = leading.map { "=+-@＝＋－＠".contains($0) } == true ||
            value.first.map { "\t\r\n".contains($0) } == true
        return "\"" + (needsPrefix ? "'" : "") + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    static func amount(_ money: Money) -> String {
        money.majorUnits.formatted(.number.locale(Locale(identifier: "en_US_POSIX"))
            .grouping(.never).precision(.fractionLength(Int(money.currency.minorUnitExponent))))
    }
}
