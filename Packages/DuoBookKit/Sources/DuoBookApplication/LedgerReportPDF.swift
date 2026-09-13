import CoreGraphics
import CoreText
import FinancialCore
import Foundation

public enum LedgerReportPDF {
    public static func render(book: LedgerBook, period: AccountingPeriod) throws -> Data {
        try render(LedgerReportExport(book: book, period: period))
    }

    public static func render(_ report: LedgerReportExport, title: String = "DuoBook Financial Statements",
                              caption: ((String, String, UInt64) -> String)? = nil) throws -> Data {
        let document = NSMutableAttributedString()
        let heading = CTFontCreateWithName("Helvetica-Bold" as CFString, 16, nil)
        let body = CTFontCreateWithName("Helvetica" as CFString, 11, nil)
        let font = NSAttributedString.Key(kCTFontAttributeName as String)

        func line(_ text: String, title: Bool = false) {
            document.append(NSAttributedString(string: text + "\n", attributes: [font: title ? heading : body]))
        }

        func amount(_ label: String, _ value: Money) {
            line("\(label)   \(value.majorUnits.formatted(.number.precision(.fractionLength(value.currency.minorUnitExponent)))) \(value.currency.rawValue)")
        }

        let start = LedgerReportExport.isoDay(report.period.start)
        let end = LedgerReportExport.isoDay(report.period.end)
        line(title, title: true)
        line(caption?(start, end, report.journalRevision) ?? "\(start) through \(end) · Journal revision \(report.journalRevision)")
        for section in report.sections {
            line("")
            line(section.name, title: true)
            for item in section.lines {
                amount(item.label, item.amount)
            }
        }

        let data = NSMutableData()
        var page = CGRect(x: 0, y: 0, width: 612, height: 792)
        guard let consumer = CGDataConsumer(data: data),
              let context = CGContext(consumer: consumer, mediaBox: &page, nil) else { throw LedgerReportPDFError.renderFailed }
        let path = CGPath(rect: page.insetBy(dx: 42, dy: 42), transform: nil)
        let framesetter = CTFramesetterCreateWithAttributedString(document)
        var position = 0
        while position < document.length {
            let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: position, length: 0), path, nil)
            let visible = CTFrameGetVisibleStringRange(frame)
            guard visible.length > 0 else { throw LedgerReportPDFError.renderFailed }
            context.beginPDFPage(nil)
            context.textMatrix = .identity
            CTFrameDraw(frame, context)
            context.endPDFPage()
            position += visible.length
        }
        context.closePDF()
        return data as Data
    }
}

public enum LedgerReportPDFError: LocalizedError {
    case renderFailed

    public var errorDescription: String? { "DuoBook could not create the PDF report." }
}
