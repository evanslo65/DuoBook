import FinancialCore

public actor InMemoryLedger {
    public let ledgerID: LedgerID
    public let baseCurrency: Currency

    private let chart: ChartOfAccounts
    private var applications: [LedgerApplicationResult] = []
    private var applicationIndexByOperation: [OperationID: Int] = [:]
    private var applicationIndexByEntry: [JournalEntryID: Int] = [:]
    private var postingIDs: Set<PostingID> = []
    private var balances: [AccountID: Money] = [:]
    private var opening: (request: OpeningPositions, cash: Money)?
    private var reversedEntries: Set<JournalEntryID> = []
    private var fxEvents: [JournalEntryID: FXJournal.Event] = [:]
    private var fxReceipts: [OperationID: (FXTransaction, LedgerApplicationResult)] = [:]
    private var fxCorrections: [OperationID: (FXCorrection, JournalCorrectionResult)] = [:]
    private var corrections: [OperationID: (request: JournalCorrection, result: JournalCorrectionResult)] = [:]

    public init(chart: ChartOfAccounts, baseCurrency: Currency) {
        self.chart = chart
        self.ledgerID = chart.ledgerID
        self.baseCurrency = baseCurrency
    }

    public func apply(_ entry: JournalEntry) throws -> LedgerApplicationResult {
        guard entry.foreignExchange == nil else { throw FXError.invalidAccounts }
        switch entry.kind {
        case .activity: break
        case .opening: throw InMemoryLedgerError.openingRequiresOpeningOperation
        case .reversal, .replacement: throw InMemoryLedgerError.correctionRequiresCorrectionOperation
        }
        guard entry.ledgerID == ledgerID else {
            throw InMemoryLedgerError.ledgerMismatch(expected: ledgerID, actual: entry.ledgerID)
        }
        if let index = applicationIndexByOperation[entry.operationID] {
            let previous = applications[index]
            guard previous.entry == entry else {
                throw InMemoryLedgerError.operationConflict(entry.operationID)
            }
            return previous
        }
        try validateActivityContext(entry)
        return try commit(entry)
    }

    public func applyOpeningPositions(_ request: OpeningPositions) throws -> LedgerApplicationResult {
        if let index = applicationIndexByOperation[request.operationID] {
            guard opening?.request == request else {
                throw InMemoryLedgerError.operationConflict(request.operationID)
            }
            return applications[index]
        }
        guard applications.isEmpty else { throw OpeningPositionsError.mustBeFirst }

        let initial = try request.makeEntry(chart: chart, baseCurrency: baseCurrency)
        let result = try commit(initial.entry)
        opening = (request, initial.cash)
        return result
    }

    public func applyCorrection(_ request: JournalCorrection) throws -> JournalCorrectionResult {
        if applicationIndexByOperation[request.operationID] != nil {
            guard let previous = corrections[request.operationID], previous.request == request else {
                throw InMemoryLedgerError.operationConflict(request.operationID)
            }
            return previous.result
        }
        guard request.reversalEntryID != request.originalEntryID, request.replacement?.id != request.originalEntryID else {
            throw JournalCorrectionError.cyclicLink(request.originalEntryID)
        }
        guard let originalIndex = applicationIndexByEntry[request.originalEntryID] else {
            throw JournalCorrectionError.originalNotFound(request.originalEntryID)
        }
        let original = applications[originalIndex].entry
        guard original.foreignExchange == nil else { throw FXError.requiresFXCorrection }
        switch original.kind {
        case .activity, .replacement: break
        case .opening, .reversal: throw JournalCorrectionError.ineligibleOriginal(original.id)
        }
        guard !reversedEntries.contains(original.id) else {
            throw JournalCorrectionError.alreadyReversed(original.id)
        }

        let reversal = try request.makeReversal(of: original, chart: chart)
        let replacement = try request.replacement.map {
            try linkedReplacement($0, originalID: original.id, operationID: request.operationID)
        }
        let committed = try commit(reversal, replacement: replacement)
        let result = JournalCorrectionResult(reversal: reversal, replacement: replacement, revision: committed.revision)
        reversedEntries.insert(original.id)
        corrections[request.operationID] = (request, result)
        return result
    }

    public func snapshot() -> LedgerSnapshot {
        LedgerSnapshot(
            ledgerID: ledgerID, baseCurrency: baseCurrency, revision: applications.last?.revision ?? 0,
            openingCash: opening?.cash ?? Money(minorUnits: 0, currency: baseCurrency),
            entries: applications.map(\.entry), debitPositiveBalances: balances
        )
    }

    public func checkIntegrity() throws {
        try LedgerIntegrity.check(LedgerIntegrityRecords(snapshot: snapshot(), accounts: chart.accountsInRollupOrder))
    }

    public func debitPositiveBalance(for accountID: AccountID) throws -> Money {
        _ = try chart.postingAccount(accountID, in: ledgerID)
        return balances[accountID] ?? Money(minorUnits: 0, currency: baseCurrency)
    }

    private func validateActivityContext(_ entry: JournalEntry) throws {
        guard entry.baseCurrency == baseCurrency else {
            throw InMemoryLedgerError.baseCurrencyMismatch(expected: baseCurrency, actual: entry.baseCurrency)
        }
        if let openingDate = opening?.request.effectiveDate, entry.effectiveDate < openingDate {
            throw InMemoryLedgerError.activityBeforeOpening(effectiveDate: entry.effectiveDate, openingDate: openingDate)
        }
    }

    private func linkedReplacement(
        _ replacement: JournalEntry, originalID: JournalEntryID, operationID: OperationID
    ) throws -> JournalEntry {
        guard replacement.kind == .activity, replacement.foreignExchange == nil else {
            throw JournalCorrectionError.ineligibleReplacement(replacement.id)
        }
        guard replacement.operationID == operationID else {
            throw JournalCorrectionError.replacementOperationMismatch(expected: operationID, actual: replacement.operationID)
        }
        guard replacement.ledgerID == ledgerID else {
            throw InMemoryLedgerError.ledgerMismatch(expected: ledgerID, actual: replacement.ledgerID)
        }
        try validateActivityContext(replacement)
        return try JournalEntry(
            kind: .replacement(of: originalID), id: replacement.id, operationID: operationID,
            ledgerID: ledgerID, effectiveDate: replacement.effectiveDate, baseCurrency: baseCurrency,
            memo: replacement.memo, postings: replacement.postings, chart: chart
        )
    }

    private func commit(_ entry: JournalEntry, replacement: JournalEntry? = nil) throws -> LedgerApplicationResult {
        guard applicationIndexByEntry[entry.id] == nil else {
            throw InMemoryLedgerError.duplicateEntry(entry.id)
        }
        if let replacement {
            guard replacement.id != entry.id, applicationIndexByEntry[replacement.id] == nil else {
                throw InMemoryLedgerError.duplicateEntry(replacement.id)
            }
        }

        var newPostingIDs: Set<PostingID> = []
        let movements = try netMovements(of: entry, newPostingIDs: &newPostingIDs)
        let replacementMovements = try replacement.map { try netMovements(of: $0, newPostingIDs: &newPostingIDs) } ?? [:]
        let updatedBalances = try balancesAfterApplying(movements, replacementMovements)

        let revision = (applications.last?.revision ?? 0) + 1
        let result = LedgerApplicationResult(entry: entry, revision: revision)
        balances.merge(updatedBalances) { _, updated in updated }
        postingIDs.formUnion(newPostingIDs)
        applicationIndexByOperation[entry.operationID] = applications.count
        applicationIndexByEntry[entry.id] = applications.count
        applications.append(result)
        if let replacement {
            applicationIndexByEntry[replacement.id] = applications.count
            applications.append(LedgerApplicationResult(entry: replacement, revision: revision))
        }
        return result
    }

    private func netMovements(
        of entry: JournalEntry, newPostingIDs: inout Set<PostingID>
    ) throws -> [AccountID: Money] {
        let zero = Money(minorUnits: 0, currency: baseCurrency)
        var movements: [AccountID: Money] = [:]
        for posting in entry.postings {
            guard !postingIDs.contains(posting.id), newPostingIDs.insert(posting.id).inserted else {
                throw InMemoryLedgerError.duplicatePosting(posting.id)
            }
            _ = try chart.postingAccount(posting.accountID, in: ledgerID)
            let movement = movements[posting.accountID, default: zero]
            switch posting.side {
            case .debit:
                movements[posting.accountID] = try movement.adding(posting.baseAmount)
            case .credit:
                movements[posting.accountID] = try movement.subtracting(posting.baseAmount)
            }
        }
        return movements
    }

    private func balancesAfterApplying(
        _ movements: [AccountID: Money], _ replacementMovements: [AccountID: Money]
    ) throws -> [AccountID: Money] {
        let zero = Money(minorUnits: 0, currency: baseCurrency)
        var updated: [AccountID: Money] = [:]
        for accountID in Set(movements.keys).union(replacementMovements.keys) {
            let balance = balances[accountID, default: zero]
            let first = movements[accountID, default: zero]
            let second = replacementMovements[accountID, default: zero]
            do {
                // Cancel opposing movements first. If their sum overflows, a fitting final
                // balance requires the existing balance to offset their shared sign.
                if let net = try? first.adding(second) {
                    updated[accountID] = try balance.adding(net)
                } else {
                    updated[accountID] = try balance.adding(first).adding(second)
                }
            } catch MoneyError.overflow {
                throw InMemoryLedgerError.balanceOverflow(accountID)
            }
        }
        return updated
    }
}

extension InMemoryLedger {
    public func applyFX(_ transaction: FXTransaction) throws -> LedgerApplicationResult {
        if applicationIndexByOperation[transaction.operationID] != nil {
            guard let previous = fxReceipts[transaction.operationID], previous.0 == transaction else {
                throw InMemoryLedgerError.operationConflict(transaction.operationID)
            }
            return previous.1
        }
        guard applicationIndexByEntry[transaction.id] == nil else { throw InMemoryLedgerError.duplicateEntry(transaction.id) }

        var events = fxEvents
        events[transaction.id] = FXJournal.Event(
            transaction: transaction, operationID: transaction.operationID, kind: .activity, sequence: applications.count
        )
        var journal = FXJournal(chart: chart, currency: baseCurrency)
        let projection = try journal.project(Array(events.values))
        guard let entry = projection[transaction.id] else { throw FXError.invalidIdentity }
        try validateActivityContext(entry)
        let revision = try publishFX(events: events, projection: projection, additions: [entry])
        let receipt = LedgerApplicationResult(entry: entry, revision: revision)
        fxReceipts[transaction.operationID] = (transaction, receipt)
        return receipt
    }

    public func applyFXCorrection(_ correction: FXCorrection) throws -> JournalCorrectionResult {
        if applicationIndexByOperation[correction.operationID] != nil {
            guard let previous = fxCorrections[correction.operationID], previous.0 == correction else {
                throw InMemoryLedgerError.operationConflict(correction.operationID)
            }
            return previous.1
        }
        guard let index = applicationIndexByEntry[correction.original] else {
            throw JournalCorrectionError.originalNotFound(correction.original)
        }
        guard !reversedEntries.contains(correction.original) else {
            throw JournalCorrectionError.alreadyReversed(correction.original)
        }
        guard let priorEvent = fxEvents[correction.original] else {
            throw JournalCorrectionError.ineligibleOriginal(correction.original)
        }
        let original = applications[index].entry
        guard applicationIndexByEntry[correction.reversalID] == nil,
              correction.reversalPostingIDs.count == 5, Set(correction.reversalPostingIDs).count == 5 else {
            throw FXError.invalidIdentity
        }

        var events = fxEvents
        events.removeValue(forKey: correction.original)
        if let replacement = correction.replacement {
            guard applicationIndexByEntry[replacement.id] == nil, replacement.id != correction.reversalID else {
                throw InMemoryLedgerError.duplicateEntry(replacement.id)
            }
            events[replacement.id] = FXJournal.Event(
                transaction: replacement, operationID: correction.operationID, kind: .replacement(of: original.id),
                sequence: priorEvent.sequence
            )
        }
        let reversal = try JournalCorrection(
            originalEntryID: original.id, reversalEntryID: correction.reversalID,
            operationID: correction.operationID, effectiveDate: original.effectiveDate,
            reversalPostingIDs: Array(correction.reversalPostingIDs.prefix(original.postings.count))
        ).makeReversal(of: original, chart: chart)
        var journal = FXJournal(chart: chart, currency: baseCurrency)
        let projection = try journal.project(Array(events.values))
        let replacement = correction.replacement.flatMap { projection[$0.id] }
        if let replacement { try validateActivityContext(replacement) }
        let revision = try publishFX(events: events, projection: projection, additions: [reversal] + (replacement.map { [$0] } ?? []))
        let receipt = JournalCorrectionResult(reversal: reversal, replacement: replacement, revision: revision)
        reversedEntries.insert(original.id)
        fxCorrections[correction.operationID] = (correction, receipt)
        return receipt
    }

    private func publishFX(
        events: [JournalEntryID: FXJournal.Event], projection: [JournalEntryID: JournalEntry], additions: [JournalEntry]
    ) throws -> UInt64 {
        let revision = (applications.last?.revision ?? 0) + 1
        let next = applications.map { result in
            LedgerApplicationResult(entry: projection[result.entry.id] ?? result.entry, revision: result.revision)
        } + additions.map { LedgerApplicationResult(entry: $0, revision: revision) }
        let entries = next.map(\.entry)
        var postingIDs: Set<PostingID> = []
        for posting in entries.lazy.flatMap(\.postings) {
            guard postingIDs.insert(posting.id).inserted else { throw InMemoryLedgerError.duplicatePosting(posting.id) }
        }
        let updated = try LedgerIntegrity.replayBalances(entries, currency: baseCurrency)

        // Historical postings are a projection. Keep original command receipts for idempotent retries.
        for (index, entry) in additions.enumerated() {
            applicationIndexByEntry[entry.id] = applications.count + index
            if index == 0 { applicationIndexByOperation[entry.operationID] = applications.count }
        }
        applications = next
        balances = updated
        self.postingIDs = postingIDs
        fxEvents = events
        return revision
    }
}
