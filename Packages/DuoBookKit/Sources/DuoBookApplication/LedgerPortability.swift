import Compression
import FinancialCore
import Foundation
import LedgerDomain

public enum PortabilityError: LocalizedError, Equatable, Sendable {
    case invalidSource, sourceTooLarge, malformedRecord(Int), sourceFormatChanged, invalidMapping
    case invalidDecision, staleReview, invalidHistory, overlappingStatement, unexplainedDifference, lockedStatement

    public var errorDescription: String? {
        switch self {
        case .invalidSource: "The file could not be read or its column headings are invalid."
        case .sourceTooLarge: "The source file or a record exceeds the import limit."
        case .malformedRecord(let number): "Check the quoting in record \(number)."
        case .sourceFormatChanged: "One or more saved column headings are missing. Update the mapping and try again."
        case .invalidMapping: "Choose distinct columns and valid accounts in the ledger currency."
        case .invalidDecision: "Select available actions for valid pending rows before applying the batch."
        case .staleReview: "The ledger or import changed during review. Reload the review and try again."
        case .invalidHistory: "An import or reconciliation record failed validation."
        case .overlappingStatement: "This account already has a completed statement covering these dates."
        case .unexplainedDifference: "The selected postings must explain the statement balance to the exact minor unit."
        case .lockedStatement: "Reopen the completed statement before correcting its reconciled entries."
        }
    }
}

public enum ImportDecision: Codable, Equatable, Hashable, Sendable {
    case post
    case link(PostingID)
    case exclude
}

public struct ImportRow: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let number: Int
    let counterPostingID: PostingID
    public let fields: [String]
    public let date: AccountingDate?
    public let movement: Money?
    public let memo: String
    public let sourceID: String?
    public let ruleOffset: AccountID?
    public package(set) var error: String?
    public package(set) var postingError: String?
    public package(set) var requiresReview = false
    public package(set) var matches: [PostingID] = []

    init(number: Int, fields: [String], date: AccountingDate? = nil, movement: Money? = nil,
         memo: String = "", sourceID: String? = nil, ruleOffset: AccountID? = nil, error: String? = nil) {
        id = UUID()
        counterPostingID = PostingID()
        self.number = number
        self.fields = fields
        self.date = date
        self.movement = movement
        self.memo = memo
        self.sourceID = sourceID
        self.ruleOffset = ruleOffset
        self.error = error
    }

    public var primaryPostingID: PostingID { PostingID(rawValue: id) }
    package var entryID: JournalEntryID { JournalEntryID(rawValue: id) }

    package func entry(profile: ImportProfile, chart: ChartOfAccounts) throws -> JournalEntry {
        guard error == nil, let date, let movement, movement.minorUnits != 0,
              movement.minorUnits != .min else { throw PortabilityError.invalidDecision }
        let account = try chart.postingAccount(profile.account, in: chart.ledgerID)
        let counterID = ruleOffset ?? (movement.minorUnits > 0 ? profile.inflowAccount : profile.outflowAccount)
        let counter = try chart.postingAccount(counterID, in: chart.ledgerID)
        let side = movement.minorUnits > 0 ? account.classification.type.normalSide : account.classification.type.normalSide.opposite
        let amount = Money(minorUnits: abs(movement.minorUnits), currency: movement.currency)
        let postings = try [(account, primaryPostingID, side), (counter, counterPostingID, side.opposite)].map { account, id, side in
            try Posting(id: id, ledgerID: chart.ledgerID, accountID: account.id, side: side, originalAmount: amount,
                        baseAmount: amount, ledgerCurrency: movement.currency, chart: chart,
                        cashFlow: account.isCash ? nil : profile.cashFlow.map { PostingCashFlow(activity: $0) })
        }
        return try JournalEntry(id: entryID, operationID: OperationID(rawValue: id), ledgerID: chart.ledgerID,
                                effectiveDate: date, baseCurrency: movement.currency, memo: memo, postings: postings, chart: chart)
    }
}

public struct ImportSession: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let source: String
    public let profile: ImportProfile
    public let stagedAt: Date
    public private(set) var rows: [ImportRow]
    public package(set) var decisions: [UUID: ImportDecision]
    package var reversalIDs: [UUID: JournalEntryID]?
    package var decisionDates: [UUID: Date]?
    private var storagePages: [Data]?
    public var reversals: [UUID: JournalEntryID] { reversalIDs ?? [:] }

    package init(source: String, profile: ImportProfile, stagedAt: Date, rows: consuming [ImportRow]) {
        id = UUID()
        self.source = source
        self.profile = profile
        self.stagedAt = stagedAt
        self.rows = rows
        decisions = [:]
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id && lhs.source == rhs.source && lhs.profile == rhs.profile
            && lhs.stagedAt == rhs.stagedAt && lhs.rows == rhs.rows && lhs.decisions == rhs.decisions
            && lhs.reversalIDs == rhs.reversalIDs && lhs.decisionDates == rhs.decisionDates
    }

    package mutating func prepareStoragePages() throws {
        if rows.count > Self.pageSize, storagePages == nil {
            storagePages = try encodeStoragePages()
        }
    }

    private func encodeStoragePages() throws -> [Data] {
        let pageEncoder = JSONEncoder()
        pageEncoder.outputFormatting = .sortedKeys
        return try stride(from: 0, to: rows.count, by: Self.pageSize).map { start in
            let end = min(start + Self.pageSize, rows.count)
            return try autoreleasepool {
                try ImportRowPage.pack(pageEncoder.encode(rowsWithoutMatches(in: start..<end)))
            }
        }
    }

    package static let pagedStorageKey = CodingUserInfoKey(rawValue: "org.duobook.paged-import-storage")
    package static let omitRowsKey = CodingUserInfoKey(rawValue: "org.duobook.omit-import-rows")
    package static let pageSize = 500

    private enum CodingKeys: String, CodingKey {
        case id, source, profile, stagedAt, rows, rowPages, decisions, reversalIDs, decisionDates, matchGroups
    }

    private struct MatchGroup: Codable {
        let candidates: [PostingID]
        let rowIndices: [Int]
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        source = try values.decode(String.self, forKey: .source)
        profile = try values.decode(ImportProfile.self, forKey: .profile)
        stagedAt = try values.decode(Date.self, forKey: .stagedAt)
        if values.contains(.rowPages) {
            guard !values.contains(.rows) else {
                throw DecodingError.dataCorruptedError(forKey: .rowPages, in: values,
                                                      debugDescription: "Import rows have multiple storage formats")
            }
            var pages = try values.nestedUnkeyedContainer(forKey: .rowPages)
            let pageDecoder = JSONDecoder()
            let legacyPageDecoder = PropertyListDecoder()
            rows = []
            var encodedPages: [Data] = []
            var canReusePages = true
            if let count = pages.count, count <= (DelimitedImport.maximumRows + Self.pageSize - 1) / Self.pageSize {
                rows.reserveCapacity(min(count * Self.pageSize, DelimitedImport.maximumRows))
            }
            while !pages.isAtEnd {
                let data = try pages.decode(Data.self)
                let page = try autoreleasepool {
                    let page = try ImportRowPage.unpack(data)
                    if page.isJSON { return try pageDecoder.decode([ImportRow].self, from: page.data) }
                    return try legacyPageDecoder.decode([ImportRow].self, from: page.data)
                }
                guard !page.isEmpty, page.count <= Self.pageSize, rows.count + page.count <= DelimitedImport.maximumRows else {
                    throw DecodingError.dataCorruptedError(in: pages, debugDescription: "Invalid import row page size")
                }
                canReusePages = canReusePages && page.allSatisfy { $0.matches.isEmpty }
                encodedPages.append(data)
                rows.append(contentsOf: page)
            }
            if canReusePages { storagePages = encodedPages }
        } else {
            rows = try values.decode([ImportRow].self, forKey: .rows)
        }
        decisions = try values.decode([UUID: ImportDecision].self, forKey: .decisions)
        reversalIDs = try values.decodeIfPresent([UUID: JournalEntryID].self, forKey: .reversalIDs)
        decisionDates = try values.decodeIfPresent([UUID: Date].self, forKey: .decisionDates)

        // Archives created before grouping keep their candidate lists inline on each row.
        let groups = try values.decodeIfPresent([MatchGroup].self, forKey: .matchGroups) ?? []
        var assigned = groups.isEmpty ? [] : Array(repeating: false, count: rows.count)
        for group in groups {
            for index in group.rowIndices {
                guard rows.indices.contains(index), rows[index].matches.isEmpty, !assigned[index] else {
                    throw DecodingError.dataCorruptedError(forKey: .matchGroups, in: values,
                                                          debugDescription: "Invalid or repeated match group row index")
                }
                assigned[index] = true
                rows[index].matches = group.candidates
            }
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id)
        try values.encode(source, forKey: .source)
        try values.encode(profile, forKey: .profile)
        try values.encode(stagedAt, forKey: .stagedAt)
        try values.encode(decisions, forKey: .decisions)
        try values.encodeIfPresent(reversalIDs, forKey: .reversalIDs)
        try values.encodeIfPresent(decisionDates, forKey: .decisionDates)

        var grouped: [[PostingID]: [Int]] = [:]
        for index in rows.indices where !rows[index].matches.isEmpty {
            grouped[rows[index].matches, default: []].append(index)
        }
        if let key = Self.omitRowsKey, encoder.userInfo[key] as? Bool == true {
            // The native export writer appends the rows in bounded batches.
        } else if let key = Self.pagedStorageKey, encoder.userInfo[key] as? Bool == true,
                  rows.count > Self.pageSize {
            try values.encode(storagePages ?? encodeStoragePages(), forKey: .rowPages)
        } else {
            try values.encode(rowsWithoutMatches(in: rows.indices), forKey: .rows)
        }
        if !grouped.isEmpty {
            let groups = grouped.map { MatchGroup(candidates: $0.key, rowIndices: $0.value) }
                .sorted { ($0.rowIndices.first ?? 0) < ($1.rowIndices.first ?? 0) }
            try values.encode(groups, forKey: .matchGroups)
        }
    }

    package func rowsWithoutMatches(in range: Range<Int>) -> [ImportRow] {
        rows[range].map { row in
            var result = row
            result.matches = []
            return result
        }
    }

    package mutating func updateMatches(snapshot: LedgerSnapshot, chart: ChartOfAccounts, history: [ImportSession]) throws {
        let index = PostingReviewIndex(snapshot, chart: chart)
        let account = try chart.postingAccount(profile.account, in: chart.ledgerID)
        let sessionID = id
        let mapping = profile
        let priorIDs = Set(history.lazy.filter { $0.id != sessionID && $0.profile.account == mapping.account && $0.profile.id == mapping.id }
            .flatMap { $0.rows.compactMap { $0.sourceID } })
        var rowSignatures: [Signature: Int] = [:]
        var repeatedSourceIDs: Set<String> = []
        do {
            var seenSourceIDs: Set<String> = []
            for row in rows where row.error == nil {
                if let date = row.date, let movement = row.movement {
                    rowSignatures[Signature(date: date, amount: movement), default: 0] += 1
                }
                if let source = row.sourceID, !seenSourceIDs.insert(source).inserted {
                    repeatedSourceIDs.insert(source)
                }
            }
        }
        var candidatesBySignature: [Signature: [PostingID]] = [:]
        for indexInRows in rows.indices {
            let row = rows[indexInRows]
            guard decisions[row.id] == nil, row.error == nil, let date = row.date, let movement = row.movement else { continue }
            let signature = Signature(date: date, amount: movement)
            let matches: [PostingID]
            if let cached = candidatesBySignature[signature] {
                matches = cached
            } else {
                matches = index.candidates(account: account.id, date: date, movement: movement)
                if rowSignatures[signature, default: 0] > 1 {
                    candidatesBySignature[signature] = matches
                }
            }
            let repeatedID = row.sourceID.map { priorIDs.contains($0) || repeatedSourceIDs.contains($0) } ?? false
            let requiresReview = !matches.isEmpty || repeatedID || rowSignatures[signature, default: 0] > 1
            if rows[indexInRows].matches != matches { rows[indexInRows].matches = matches }
            if rows[indexInRows].requiresReview != requiresReview {
                storagePages = nil
                rows[indexInRows].requiresReview = requiresReview
            }
        }
    }

    private struct Signature: Hashable {
        let date: AccountingDate
        let amount: Money
    }
}

private enum ImportRowPage {
    private static let legacySignature: [UInt8] = [0x44, 0x42, 0x50, 1]
    private static let jsonSignature: [UInt8] = [0x44, 0x42, 0x50, 2]
    private static let headerSize = 8
    private static let maximumUnpackedBytes = 64 * 1024 * 1024

    static func pack(_ page: Data) -> Data {
        guard page.count > headerSize, page.count <= maximumUnpackedBytes else { return page }
        var buffer = Data(count: page.count)
        let count = buffer.withUnsafeMutableBytes { destination in
            page.withUnsafeBytes { source in
                guard let output = destination.bindMemory(to: UInt8.self).baseAddress,
                      let input = source.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_encode_buffer(output, destination.count, input, source.count, nil, COMPRESSION_LZFSE)
            }
        }
        guard count > 0, count + headerSize < page.count else { return page }
        let size = UInt32(page.count).bigEndian
        var result = Data(jsonSignature)
        withUnsafeBytes(of: size) { result.append(contentsOf: $0) }
        result.append(buffer.prefix(count))
        return result
    }

    static func unpack(_ page: Data) throws -> (data: Data, isJSON: Bool) {
        let isJSON = page.starts(with: jsonSignature)
        guard isJSON || page.starts(with: legacySignature) else { return (page, page.first == 0x5B) }
        let size = page.dropFirst(jsonSignature.count).prefix(4).reduce(0) { ($0 << 8) | Int($1) }
        guard page.count > headerSize, size > 0, size <= maximumUnpackedBytes else {
            throw PortabilityError.invalidHistory
        }
        var buffer = Data(count: size + 1)
        let count = buffer.withUnsafeMutableBytes { destination in
            page.withUnsafeBytes { source in
                guard let output = destination.bindMemory(to: UInt8.self).baseAddress,
                      let input = source.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(output, destination.count, input.advanced(by: headerSize),
                                                 source.count - headerSize, nil, COMPRESSION_LZFSE)
            }
        }
        guard count == size else { throw PortabilityError.invalidHistory }
        buffer.removeLast()
        return (buffer, isJSON)
    }
}

public enum StatementPostingStatus: String, Sendable {
    case uncleared, cleared, reconciled
}

public struct StatementReconciliation: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let account: AccountID
    public let start: AccountingDate
    public let end: AccountingDate
    public let opening: Money
    public let closing: Money
    public let postings: [PostingID]
    public package(set) var reopenedAt: Date?
    package var checkedAt: Date?
    private var checkedLines: [PostingID: Witness]?

    private struct Witness: Codable, Equatable, Sendable {
        let entry: JournalEntryID
        let side: PostingSide
        let amount: Money
        let date: AccountingDate
        let alreadyReversed: Bool
    }

    public init(id: UUID = UUID(), account: AccountID, start: AccountingDate, end: AccountingDate,
                opening: Money, closing: Money, postings: [PostingID]) {
        self.id = id
        self.account = account
        self.start = start
        self.end = end
        self.opening = opening
        self.closing = closing
        self.postings = postings
    }

    public func difference(in snapshot: LedgerSnapshot, chart: ChartOfAccounts) throws -> Money {
        try difference(index: PostingReviewIndex(snapshot), chart: chart, base: snapshot.baseCurrency)
    }

    package mutating func complete(in snapshot: LedgerSnapshot, at time: Date) throws {
        guard reopenedAt == nil, checkedAt == nil else { throw PortabilityError.invalidHistory }
        checkedAt = time
        checkedLines = try witnesses(index: PostingReviewIndex(snapshot))
    }

    fileprivate var hasReviewEvidence: Bool {
        checkedAt?.timeIntervalSinceReferenceDate.isFinite == true
            && checkedLines?.count == postings.count
            && (reopenedAt?.timeIntervalSinceReferenceDate.isFinite ?? true)
    }

    package func sameRequest(as other: Self) -> Bool {
        id == other.id && account == other.account && start == other.start && end == other.end
            && opening == other.opening && closing == other.closing && postings == other.postings
    }

    private func witnesses(index: PostingReviewIndex) throws -> [PostingID: Witness] {
        var result: [PostingID: Witness] = [:]
        for id in postings {
            guard let (entry, line) = index.byPosting[id], result[id] == nil else { throw PortabilityError.invalidHistory }
            result[id] = Witness(entry: entry.id, side: line.side, amount: line.originalAmount,
                                 date: entry.effectiveDate, alreadyReversed: index.reversed.contains(entry.id))
        }
        return result
    }

    fileprivate func difference(index: PostingReviewIndex, chart: ChartOfAccounts, base: Currency) throws -> Money {
        let account = try chart.postingAccount(account, in: chart.ledgerID)
        guard account.classification.type == .asset || account.classification.type == .liability,
              start <= end, opening.currency == (account.currency ?? base),
              opening.currency == closing.currency, Set(postings).count == postings.count else {
            throw PortabilityError.invalidHistory
        }
        if let checkedLines, try checkedLines != witnesses(index: index) { throw PortabilityError.lockedStatement }
        var calculated = opening
        for id in postings {
            guard let (entry, line) = index.byPosting[id], line.accountID == account.id,
                  entry.effectiveDate >= start, entry.effectiveDate <= end else { throw PortabilityError.invalidHistory }
            let movement = line.side == account.classification.type.normalSide ? line.originalAmount : try line.originalAmount.negated()
            calculated = try calculated.adding(movement)
        }
        return try closing.subtracting(calculated)
    }
}

public struct LedgerPortability: Codable, Equatable, Sendable {
    public package(set) var profiles: [ImportProfile] = []
    public package(set) var sessions: [ImportSession] = []
    public package(set) var reconciliations: [StatementReconciliation] = []
    package var storedSecurityStatements: [SecurityReconciliation]?
    public var securityStatements: [SecurityReconciliation] { storedSecurityStatements ?? [] }

    public init() {}

    public func status(of posting: PostingID) -> StatementPostingStatus {
        if reconciliations.contains(where: { $0.reopenedAt == nil && $0.postings.contains(posting) }) { return .reconciled }
        for session in sessions {
            if session.decisions[posting.rawValue] == .post || session.decisions.values.contains(.link(posting)) { return .cleared }
        }
        return .uncleared
    }

    package func checkJournal(_ snapshot: LedgerSnapshot, chart: ChartOfAccounts, checkImports: Bool = false) throws {
        if reconciliations.isEmpty, !checkImports { return }
        let index = PostingReviewIndex(snapshot)
        guard reconciliations.allSatisfy(\.hasReviewEvidence) else { throw PortabilityError.invalidHistory }
        let active = reconciliations.filter { $0.reopenedAt == nil }
            .sorted { $0.start < $1.start }
        var previousByAccount: [AccountID: StatementReconciliation] = [:]
        for statement in active {
            if let previous = previousByAccount[statement.account] {
                guard previous.end < statement.start else { throw PortabilityError.overlappingStatement }
                if try previous.end.successor() == statement.start, previous.closing != statement.opening {
                    throw PortabilityError.unexplainedDifference
                }
            }
            previousByAccount[statement.account] = statement
            guard try statement.difference(index: index, chart: chart, base: snapshot.baseCurrency).minorUnits == 0 else {
                throw PortabilityError.unexplainedDifference
            }
        }
        guard checkImports else { return }
        guard Set(profiles.map(\.id)).count == profiles.count, Set(sessions.map(\.id)).count == sessions.count,
              Set(reconciliations.map(\.id)).count == reconciliations.count else { throw PortabilityError.invalidHistory }
        for profile in profiles { try profile.validate(chart: chart, currency: snapshot.baseCurrency) }
        var rowIDs: Set<UUID> = []
        for session in sessions {
            try session.profile.validate(chart: chart, currency: snapshot.baseCurrency)
            var previous = 0
            var found = 0
            for row in session.rows {
                guard rowIDs.insert(row.id).inserted, row.number > previous else { throw PortabilityError.invalidHistory }
                previous = row.number
                guard let decision = session.decisions[row.id] else { continue }
                found += 1
                guard row.error == nil, let day = row.date, let movement = row.movement else { throw PortabilityError.invalidHistory }
                switch decision {
                case .post:
                    guard let (entry, _) = index.byPosting[row.primaryPostingID],
                          try entry == row.entry(profile: session.profile, chart: chart) else { throw PortabilityError.invalidHistory }
                case .link(let id):
                    guard let (entry, posting) = index.byPosting[id],
                          abs(entry.effectiveDate.ordinal - day.ordinal) <= PostingReviewIndex.dateTolerance,
                          posting.accountID == session.profile.account,
                          posting.originalAmount.currency == movement.currency, movement.minorUnits != .min,
                          posting.originalAmount.minorUnits == abs(movement.minorUnits),
                          let account = try? chart.postingAccount(posting.accountID, in: chart.ledgerID),
                          posting.side == (movement.minorUnits > 0 ? account.classification.type.normalSide : account.classification.type.normalSide.opposite)
                    else { throw PortabilityError.invalidHistory }
                case .exclude: break
                }
            }
            let decisionDates = session.decisionDates ?? [:]
            guard found == session.decisions.count, Set(decisionDates.keys) == Set(session.decisions.keys),
                  decisionDates.values.allSatisfy({ $0.timeIntervalSinceReferenceDate.isFinite }),
                  session.stagedAt.timeIntervalSinceReferenceDate.isFinite else { throw PortabilityError.invalidHistory }
            for (row, reversal) in session.reversals {
                guard session.decisions[row] == .post,
                      index.byEntry[reversal]?.kind == .reversal(of: JournalEntryID(rawValue: row)) else {
                    throw PortabilityError.invalidHistory
                }
            }
        }
    }
}

private struct PostingReviewIndex {
    static let dateTolerance = 3
    private static let candidateLimit = 50

    struct Key: Hashable {
        let account: AccountID
        let day: Int
        let movement: Money
    }

    let byPosting: [PostingID: (JournalEntry, Posting)]
    let reversed: Set<JournalEntryID>
    let byEntry: [JournalEntryID: JournalEntry]
    let matches: [Key: [PostingID]]

    init(_ snapshot: LedgerSnapshot, chart: ChartOfAccounts? = nil) {
        reversed = Set(snapshot.entries.compactMap { if case .reversal(let original) = $0.kind { original } else { nil } })
        var postings: [PostingID: (JournalEntry, Posting)] = [:]
        var matches: [Key: [PostingID]] = [:]
        for entry in snapshot.entries {
            for posting in entry.postings {
                postings[posting.id] = (entry, posting)
                guard let chart, entry.kind != .opening, !reversed.contains(entry.id),
                      let account = try? chart.postingAccount(posting.accountID, in: chart.ledgerID) else { continue }
                let amount = posting.originalAmount
                let units = posting.side == account.classification.type.normalSide ? amount.minorUnits : -amount.minorUnits
                let key = Key(account: posting.accountID, day: entry.effectiveDate.ordinal,
                              movement: Money(minorUnits: units, currency: amount.currency))
                if matches[key, default: []].count < Self.candidateLimit { matches[key, default: []].append(posting.id) }
            }
        }
        byEntry = Dictionary(uniqueKeysWithValues: snapshot.entries.map { ($0.id, $0) })
        byPosting = postings
        self.matches = matches
    }
}

private extension PostingReviewIndex {
    func candidates(account: AccountID, date: AccountingDate, movement: Money) -> [PostingID] {
        let day = date.ordinal
        let keys = [day] + (1...Self.dateTolerance).flatMap { [day - $0, day + $0] }
        return Array(keys.lazy.flatMap { matches[Key(account: account, day: $0, movement: movement)] ?? [] }
            .prefix(Self.candidateLimit))
    }
}

private extension AccountingDate {
    // Count Gregorian days from March so leap days close their year.
    var ordinal: Int {
        let shiftedYear = month < 3 ? year - 1 : year
        let shiftedMonth = month < 3 ? month + 9 : month - 3
        return 365 * shiftedYear + shiftedYear / 4 - shiftedYear / 100 + shiftedYear / 400
            + (153 * shiftedMonth + 2) / 5 + day
    }
}
