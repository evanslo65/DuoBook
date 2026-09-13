import FinancialCore
import Foundation
import LedgerDomain

public enum ImportDelimiter: String, CaseIterable, Codable, Sendable {
    case comma, tab, semicolon

    var character: UInt8 {
        switch self {
        case .comma: 44
        case .tab: 9
        case .semicolon: 59
        }
    }
}

public enum ImportEncoding: String, CaseIterable, Codable, Sendable {
    case unicode, windows1252
}

public enum ImportDateFormat: String, CaseIterable, Codable, Sendable {
    case yearMonthDay = "YYYY-MM-DD"
    case monthDayYear = "MM/DD/YYYY"
    case dayMonthYear = "DD/MM/YYYY"

    func parse(_ value: String) throws -> AccountingDate {
        let separator: Character = self == .yearMonthDay ? "-" : "/"
        let parts = value.split(separator: separator, omittingEmptySubsequences: false)
        let widths = self == .yearMonthDay ? [4, 2, 2] : [2, 2, 4]
        guard parts.count == 3, zip(parts, widths).allSatisfy({ $0.count == $1 && $0.utf8.allSatisfy(isDigit) }) else {
            throw AccountingDateError.invalidDate
        }
        let values = parts.compactMap { Int($0) }
        guard values.count == 3 else { throw AccountingDateError.invalidDate }
        switch self {
        case .yearMonthDay: return try AccountingDate(year: values[0], month: values[1], day: values[2])
        case .monthDayYear: return try AccountingDate(year: values[2], month: values[0], day: values[1])
        case .dayMonthYear: return try AccountingDate(year: values[2], month: values[1], day: values[0])
        }
    }
}

public enum ImportNumberFormat: String, CaseIterable, Codable, Sendable {
    case decimalPoint, decimalComma

    public func parse(_ value: String, currency: Currency) throws -> Money {
        var text = value.trimmingCharacters(in: .whitespacesAndNewlines)[...]
        let negative = text.first == "-"
        if negative || text.first == "+" { text = text.dropFirst() }
        let separator: Character = self == .decimalPoint ? "." : ","
        let grouping: Character = self == .decimalPoint ? "," : "."
        let parts = text.split(separator: separator, omittingEmptySubsequences: false)
        guard let integer = parts.first, parts.count <= 2 else { throw MoneyError.invalidAmount }
        let groups = integer.split(separator: grouping, omittingEmptySubsequences: false)
        guard let firstGroup = groups.first, !firstGroup.isEmpty,
              groups.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy(isDigit) }),
              groups.count == 1 || (firstGroup.count <= 3 && groups.dropFirst().allSatisfy({ $0.count == 3 })) else {
            throw MoneyError.invalidAmount
        }
        let fraction = parts.count == 2 ? String(parts[1]) : ""
        guard parts.count == 1 || (!fraction.isEmpty && fraction.utf8.allSatisfy(isDigit)) else {
            throw MoneyError.invalidAmount
        }
        let integerDigits = groups.joined()
        guard integerDigits.count <= 19, fraction.count <= 18,
              let decimal = Decimal(string: (negative ? "-" : "") + integerDigits + "." + fraction,
                                    locale: Locale(identifier: "en_US_POSIX")) else {
            throw MoneyError.invalidAmount
        }
        return try Money(exactMajorUnits: decimal, currency: currency)
    }
}

private func isDigit(_ byte: UInt8) -> Bool { (48...57).contains(byte) }

public struct ImportRule: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var descriptionContains: String
    public var merchant: String
    public var offset: AccountID?

    public init(id: UUID = UUID(), descriptionContains: String = "", merchant: String = "", offset: AccountID? = nil) {
        self.id = id
        self.descriptionContains = descriptionContains
        self.merchant = merchant
        self.offset = offset
    }
}

public struct ImportProfile: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let name: String
    public let delimiter: ImportDelimiter
    public let encoding: ImportEncoding
    public let dateColumn: String
    public let amountColumn: String
    public let memoColumn: String?
    public let identityColumn: String?
    public let dateFormat: ImportDateFormat
    public let numberFormat: ImportNumberFormat
    public let positiveIsInflow: Bool
    public let cashFlow: CashFlowActivity?
    public let account: AccountID
    public let inflowAccount: AccountID
    public let outflowAccount: AccountID
    private let orderedRules: [ImportRule]?
    public var rules: [ImportRule] { orderedRules ?? [] }

    public init(id: UUID = UUID(), name: String, delimiter: ImportDelimiter, dateColumn: String,
                amountColumn: String, memoColumn: String? = nil, identityColumn: String? = nil,
                encoding: ImportEncoding = .unicode, dateFormat: ImportDateFormat = .yearMonthDay,
                numberFormat: ImportNumberFormat = .decimalPoint, positiveIsInflow: Bool = true, cashFlow: CashFlowActivity? = nil,
                account: AccountID, inflowAccount: AccountID, outflowAccount: AccountID, rules: [ImportRule] = []) {
        self.id = id
        self.name = name
        self.delimiter = delimiter
        self.encoding = encoding
        self.dateColumn = dateColumn
        self.amountColumn = amountColumn
        self.memoColumn = memoColumn
        self.identityColumn = identityColumn
        self.dateFormat = dateFormat
        self.numberFormat = numberFormat
        self.positiveIsInflow = positiveIsInflow
        self.cashFlow = cashFlow
        self.account = account
        self.inflowAccount = inflowAccount
        self.outflowAccount = outflowAccount
        orderedRules = rules.isEmpty ? nil : rules
    }

    package func validate(chart: ChartOfAccounts, currency: Currency) throws {
        let columns = [dateColumn, amountColumn, memoColumn, identityColumn].compactMap { $0 }
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              Set(columns).count == columns.count, columns.allSatisfy({ !$0.isEmpty }),
              account != inflowAccount, account != outflowAccount,
              rules.count <= 25, Set(rules.map(\.id)).count == rules.count,
              rules.allSatisfy({ !$0.descriptionContains.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                  && $0.offset != account && ($0.offset != nil || !$0.merchant.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }) else { throw PortabilityError.invalidMapping }
        for id in Set([account, inflowAccount, outflowAccount] + rules.compactMap(\.offset)) {
            let account = try chart.postingAccount(id, in: chart.ledgerID)
            guard (account.currency ?? currency) == currency else { throw PortabilityError.invalidMapping }
        }
    }
}

public enum DelimitedImport {
    static let maximumRows = 100_000
    public static let maximumBytes = 32 * 1024 * 1024

    public static func columns(in data: Data, delimiter: ImportDelimiter, encoding: ImportEncoding) throws -> [String] {
        var reader = try DelimitedReader(data, delimiter: delimiter, encoding: encoding)
        return try reader.header()
    }

    public static func columns(in url: URL, delimiter: ImportDelimiter, encoding: ImportEncoding) throws -> [String] {
        try withFile(at: url) { input in
            var reader = try DelimitedReader(input: input, delimiter: delimiter, encoding: encoding)
            return try reader.header()
        }
    }

    package static func normalize(_ url: URL, profile: ImportProfile, currency: Currency) throws -> [ImportRow] {
        try withFile(at: url) { input in
            let reader = try DelimitedReader(input: input, delimiter: profile.delimiter, encoding: profile.encoding)
            return try normalize(reader, profile: profile, currency: currency)
        }
    }

    private static func withFile<T>(at url: URL, read: (DelimitedInput) throws -> T) throws -> T {
        let accessible = url.startAccessingSecurityScopedResource()
        defer { if accessible { url.stopAccessingSecurityScopedResource() } }
        var url = url
        url.removeAllCachedResourceValues()
        let metadata = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard metadata.isRegularFile == true else { throw PortabilityError.invalidSource }
        if let size = metadata.fileSize, size > maximumBytes { throw PortabilityError.sourceTooLarge }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        return try read(DelimitedInput(file: handle))
    }

    package static func normalize(_ data: Data, profile: ImportProfile, currency: Currency) throws -> [ImportRow] {
        let reader = try DelimitedReader(data, delimiter: profile.delimiter, encoding: profile.encoding)
        return try normalize(reader, profile: profile, currency: currency)
    }

    private static func normalize(_ input: DelimitedReader, profile: ImportProfile, currency: Currency) throws -> [ImportRow] {
        var reader = input
        let header = try reader.header()
        guard let date = header.firstIndex(of: profile.dateColumn), let amount = header.firstIndex(of: profile.amountColumn),
              profile.memoColumn.map(header.contains) ?? true,
              profile.identityColumn.map(header.contains) ?? true else { throw PortabilityError.sourceFormatChanged }
        let memo = profile.memoColumn.flatMap { header.firstIndex(of: $0) }
        let identity = profile.identityColumn.flatMap { header.firstIndex(of: $0) }
        var rows: [ImportRow] = []
        var reachedEnd = false
        while !reachedEnd {
            try autoreleasepool {
                for _ in 0..<ImportSession.pageSize {
                    guard let fields = try reader.next() else {
                        reachedEnd = true
                        return
                    }
                    if fields == [""] { continue }
                    guard rows.count < maximumRows else { throw PortabilityError.sourceTooLarge }
                    let number = reader.recordNumber
                    guard fields.count == header.count else {
                        rows.append(ImportRow(number: number, fields: fields, error: "Column count differs from the header."))
                        continue
                    }
                    let description = memo.map { fields[$0] } ?? ""
                    let identifier = identity.map { fields[$0].trimmingCharacters(in: .whitespacesAndNewlines) }
                    do {
                        let day = try profile.dateFormat.parse(fields[date].trimmingCharacters(in: .whitespacesAndNewlines))
                        var movement = try profile.numberFormat.parse(fields[amount], currency: currency)
                        if !profile.positiveIsInflow { movement = try movement.negated() }
                        guard movement.minorUnits != 0, movement.minorUnits != .min else { throw MoneyError.invalidAmount }
                        let rule = profile.rules.first {
                            description.range(of: $0.descriptionContains, options: [.caseInsensitive, .diacriticInsensitive],
                                              locale: Locale(identifier: "en_US_POSIX")) != nil
                        }
                        let alias = rule?.merchant.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                        rows.append(ImportRow(number: number, fields: fields, date: day, movement: movement,
                                              memo: alias.isEmpty ? description : alias, sourceID: identifier == "" ? nil : identifier,
                                              ruleOffset: rule?.offset))
                    } catch {
                        rows.append(ImportRow(number: number, fields: fields, memo: description,
                                              error: "Enter a valid date and a nonzero amount with exact currency precision."))
                    }
                }
            }
        }
        return rows
    }
}

private struct DelimitedInput {
    private var buffer: Data
    private var position: Data.Index
    private var bytesRead: Int
    private let file: FileHandle?

    init(data: Data) throws {
        guard data.count <= DelimitedImport.maximumBytes else { throw PortabilityError.sourceTooLarge }
        buffer = data
        position = data.startIndex
        bytesRead = data.count
        file = nil
    }

    init(file: FileHandle) {
        buffer = Data()
        position = 0
        bytesRead = 0
        self.file = file
    }

    mutating func take() throws -> UInt8? {
        if position == buffer.endIndex {
            guard let file, let chunk = try file.read(upToCount: 64 * 1024), !chunk.isEmpty else { return nil }
            guard chunk.count <= DelimitedImport.maximumBytes - bytesRead else { throw PortabilityError.sourceTooLarge }
            bytesRead += chunk.count
            buffer = chunk
            position = chunk.startIndex
        }
        let byte = buffer[position]
        position += 1
        return byte
    }
}

private struct DelimitedReader {
    private var input: DelimitedInput
    private var prefix: ArraySlice<UInt8>
    private let encoding: String.Encoding
    private let separator: UInt16
    private var pending: UInt16?
    private(set) var recordNumber = 0

    init(_ data: Data, delimiter: ImportDelimiter, encoding: ImportEncoding) throws {
        try self.init(input: DelimitedInput(data: data), delimiter: delimiter, encoding: encoding)
    }

    init(input: DelimitedInput, delimiter: ImportDelimiter, encoding: ImportEncoding) throws {
        var input = input
        var start: [UInt8] = []
        for _ in 0..<3 {
            if let byte = try input.take() { start.append(byte) }
        }
        if encoding == .windows1252 {
            self.encoding = .windowsCP1252
            prefix = start[...]
        } else if start.starts(with: [0xFF, 0xFE]) {
            self.encoding = .utf16LittleEndian
            prefix = start.dropFirst(2)
        } else if start.starts(with: [0xFE, 0xFF]) {
            self.encoding = .utf16BigEndian
            prefix = start.dropFirst(2)
        } else {
            self.encoding = .utf8
            prefix = start.starts(with: [0xEF, 0xBB, 0xBF]) ? [] : start[...]
        }
        self.input = input
        separator = UInt16(delimiter.character)
    }

    mutating func header() throws -> [String] {
        guard let fields = try next() else { throw PortabilityError.invalidSource }
        let columns = fields.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard columns.allSatisfy({ !$0.isEmpty }), Set(columns).count == columns.count else {
            throw PortabilityError.invalidSource
        }
        return columns
    }

    mutating func next() throws -> [String]? {
        guard let first = try take() else { return nil }
        recordNumber += 1
        pending = first
        var row: [String] = []
        var field: [UInt8] = []
        var quoted = false
        var closed = false
        while let unit = try take() {
            if quoted {
                if unit == 34 {
                    pending = try take()
                    if pending == 34 {
                        append(unit, to: &field)
                        pending = nil
                    } else {
                        quoted = false
                        closed = true
                    }
                } else {
                    append(unit, to: &field)
                }
            } else if unit == separator {
                row.append(try decode(field))
                field.removeAll(keepingCapacity: true)
                closed = false
            } else if unit == 10 || unit == 13 {
                if unit == 13 {
                    pending = try take()
                    if pending == 10 { pending = nil }
                }
                row.append(try decode(field))
                return row
            } else if unit == 34, field.isEmpty, !closed {
                quoted = true
            } else {
                guard !closed, unit != 34 else { throw PortabilityError.malformedRecord(recordNumber) }
                append(unit, to: &field)
            }
            guard field.count <= 131_072, row.count < 256 else { throw PortabilityError.sourceTooLarge }
        }
        guard !quoted else { throw PortabilityError.malformedRecord(recordNumber) }
        row.append(try decode(field))
        return row
    }

    private func decode(_ field: [UInt8]) throws -> String {
        guard let value = String(bytes: field, encoding: encoding) else { throw PortabilityError.invalidSource }
        guard value.utf8.count <= 65_536 else { throw PortabilityError.sourceTooLarge }
        return value
    }

    private func append(_ unit: UInt16, to field: inout [UInt8]) {
        let low = UInt8(truncatingIfNeeded: unit)
        let high = UInt8(unit >> 8)
        switch encoding {
        case .utf16LittleEndian:
            field.append(low)
            field.append(high)
        case .utf16BigEndian:
            field.append(high)
            field.append(low)
        default: field.append(low)
        }
    }

    private mutating func takeByte() throws -> UInt8? {
        if let byte = prefix.popFirst() { return byte }
        return try input.take()
    }

    private mutating func take() throws -> UInt16? {
        if let unit = pending {
            pending = nil
            return unit
        }
        guard let first = try takeByte() else { return nil }
        switch encoding {
        case .utf16LittleEndian, .utf16BigEndian:
            guard let second = try takeByte() else { throw PortabilityError.invalidSource }
            return encoding == .utf16LittleEndian
                ? UInt16(first) | (UInt16(second) << 8)
                : (UInt16(first) << 8) | UInt16(second)
        default:
            return UInt16(first)
        }
    }
}
