import FinancialCore
import Foundation

public enum LedgerIntegrity {
    /// Checks the records and their derived balances in memory. Throws the first integrity error.
    public static func check(_ records: LedgerIntegrityRecords) throws {
        let chart = try ChartOfAccounts(ledgerID: records.ledgerID, accounts: records.accounts)
        let entries = try validatedEntries(in: records, chart: chart)
        let history = try checkHistory(entries, chart: chart, currency: records.baseCurrency)
        guard history.revision == records.revision else {
            throw LedgerIntegrityError.revisionMismatch(expected: history.revision, actual: records.revision)
        }
        guard history.openingCash == records.openingCash else {
            throw LedgerIntegrityError.openingCashMismatch(expected: history.openingCash, actual: records.openingCash)
        }
        let replay = try replayBalances(entries, currency: records.baseCurrency)
        let recorded = records.debitPositiveBalances
        let accountIDs = Set(replay.keys).union(recorded.keys).sorted { $0.rawValue.uuidString < $1.rawValue.uuidString }
        for accountID in accountIDs {
            let expected = replay[accountID]
            guard expected == recorded[accountID] else {
                throw LedgerIntegrityError.balanceMismatch(accountID: accountID, expected: expected, actual: recorded[accountID])
            }
        }
    }

    private static func validatedEntries(
        in records: LedgerIntegrityRecords, chart: ChartOfAccounts
    ) throws -> [JournalEntry] {
        var entriesByID: [JournalEntryID: LedgerIntegrityRecords.Entry] = [:]
        for entry in records.entries {
            guard entriesByID.updateValue(entry, forKey: entry.id) == nil else { throw LedgerIntegrityError.duplicateEntry(entry.id) }
            guard entry.ledgerID == records.ledgerID else { throw LedgerIntegrityError.entryLedgerMismatch(entry.id) }
            guard entry.baseCurrency == records.baseCurrency else { throw LedgerIntegrityError.entryCurrencyMismatch(entry.id) }
        }

        var postingIDs: Set<PostingID> = []
        var postingsByEntry: [JournalEntryID: [Posting]] = [:]
        for line in records.lines {
            guard let header = entriesByID[line.entryID] else {
                throw LedgerIntegrityError.orphanPosting(postingID: line.id, entryID: line.entryID)
            }
            guard postingIDs.insert(line.id).inserted else { throw LedgerIntegrityError.duplicatePosting(line.id) }
            guard line.ledgerID == records.ledgerID else { throw LedgerIntegrityError.postingLedgerMismatch(line.id) }

            do {
                let posting = try Posting(
                    id: line.id, ledgerID: line.ledgerID, accountID: line.accountID, side: PostingSide(validating: line.side),
                    originalAmount: line.originalAmount, baseAmount: line.baseAmount,
                    ledgerCurrency: records.baseCurrency, chart: chart, cashFlow: line.cashFlow,
                    permitsForeign: header.foreignExchange != nil
                )
                postingsByEntry[line.entryID, default: []].append(posting)
            } catch let error as PostingValidationError {
                throw LedgerIntegrityError.invalidPosting(line.id, error)
            }
        }

        return try records.entries.map { entry in
            do {
                return try JournalEntry(
                    kind: entry.kind, id: entry.id, operationID: entry.operationID, ledgerID: entry.ledgerID,
                    effectiveDate: entry.effectiveDate, baseCurrency: entry.baseCurrency,
                    postings: postingsByEntry[entry.id, default: []], chart: chart, foreignExchange: entry.foreignExchange
                )
            } catch let error as JournalEntryValidationError {
                throw LedgerIntegrityError.invalidEntry(entry.id, error)
            }
        }
    }

    private static func checkHistory(
        _ entries: [JournalEntry], chart: ChartOfAccounts, currency: Currency
    ) throws -> (revision: UInt64, openingCash: Money) {
        var priorEntries: [JournalEntryID: JournalEntry] = [:]
        var operations: Set<OperationID> = []
        var reversed: Set<JournalEntryID> = []
        var previous: JournalEntry?
        var openingDate: AccountingDate?
        var cash = Money(minorUnits: 0, currency: currency)

        for entry in entries {
            if let openingDate, entry.effectiveDate < openingDate {
                throw LedgerIntegrityError.activityBeforeOpening(entry.id)
            }

            if case .replacement(let originalID) = entry.kind {
                guard previous?.kind == .reversal(of: originalID), previous?.operationID == entry.operationID else {
                    throw LedgerIntegrityError.invalidCorrectionLink(entryID: entry.id, originalID: originalID)
                }
            } else {
                guard operations.insert(entry.operationID).inserted else {
                    throw LedgerIntegrityError.duplicateOperation(entry.operationID)
                }
                switch entry.kind {
                case .activity, .replacement:
                    break
                case .opening:
                    guard previous == nil else { throw LedgerIntegrityError.invalidOpening(entry.id) }
                    cash = try openingCash(in: entry, chart: chart)
                    openingDate = entry.effectiveDate
                case .reversal(let originalID):
                    guard let original = priorEntries[originalID] else {
                        throw LedgerIntegrityError.invalidCorrectionLink(entryID: entry.id, originalID: originalID)
                    }
                    try checkReversal(entry, of: original)
                    guard reversed.insert(originalID).inserted else {
                        throw LedgerIntegrityError.duplicateReversal(originalID)
                    }
                }
            }
            priorEntries[entry.id] = entry
            previous = entry
        }

        return (UInt64(operations.count), cash)
    }

    private static func checkReversal(_ reversal: JournalEntry, of original: JournalEntry) throws {
        switch original.kind {
        case .activity, .replacement: break
        case .opening, .reversal:
            throw LedgerIntegrityError.invalidCorrectionLink(entryID: reversal.id, originalID: original.id)
        }
        guard reversal.effectiveDate >= original.effectiveDate else {
            throw LedgerIntegrityError.invalidCorrectionLink(entryID: reversal.id, originalID: original.id)
        }
        guard reversal.foreignExchange == (try original.foreignExchange?.reversed()),
              reversal.postings.count == original.postings.count,
              zip(reversal.postings, original.postings).allSatisfy({ reversalLine, sourceLine in
                  reversalLine.accountID == sourceLine.accountID &&
                  reversalLine.side == sourceLine.side.opposite &&
                  reversalLine.originalAmount == sourceLine.originalAmount &&
                  reversalLine.baseAmount == sourceLine.baseAmount &&
                  reversalLine.cashFlow == sourceLine.cashFlow
              }) else {
            throw LedgerIntegrityError.reversalPostingMismatch(reversal.id)
        }
    }

    private static func openingCash(in entry: JournalEntry, chart: ChartOfAccounts) throws -> Money {
        var cash = Money(minorUnits: 0, currency: entry.baseCurrency)
        var accountIDs: Set<AccountID> = []
        var hasEquityOffset = false
        for posting in entry.postings {
            let account = try chart.postingAccount(posting.accountID, in: entry.ledgerID)
            guard accountIDs.insert(account.id).inserted else {
                throw LedgerIntegrityError.invalidOpening(entry.id)
            }
            switch account.classification.type {
            case .asset, .liability:
                guard posting.side == account.classification.normalSide else {
                    throw LedgerIntegrityError.invalidOpening(entry.id)
                }
                if account.isCash { cash = try cash.adding(posting.baseAmount) }
            case .equity:
                guard !hasEquityOffset else { throw LedgerIntegrityError.invalidOpening(entry.id) }
                hasEquityOffset = true
            case .income, .expense:
                throw LedgerIntegrityError.invalidOpening(entry.id)
            }
        }
        return cash
    }

    static func replayBalances(_ entries: [JournalEntry], currency: Currency) throws -> [AccountID: Money] {
        // Narrow at each committed operation, after any reversal and replacement have canceled.
        var replay: [AccountID: Money] = [:]
        var pending: [AccountID: Decimal] = [:]
        for (index, entry) in entries.enumerated() {
            for posting in entry.postings {
                let accountID = posting.accountID
                let amount = Decimal(posting.baseAmount.minorUnits)
                var movement = posting.side == .debit ? amount : -amount
                var total = pending[accountID] ?? Decimal(replay[accountID]?.minorUnits ?? 0)
                var result = Decimal()
                guard NSDecimalAdd(&result, &total, &movement, .plain) == .noError else {
                    throw LedgerIntegrityError.balanceOverflow(accountID)
                }
                pending[accountID] = result
            }

            let nextIndex = index + 1
            if nextIndex < entries.count, entries[nextIndex].operationID == entry.operationID { continue }
            for (accountID, amount) in pending {
                guard amount >= Decimal(Int64.min), amount <= Decimal(Int64.max) else {
                    throw LedgerIntegrityError.balanceOverflow(accountID)
                }
                replay[accountID] = Money(minorUnits: NSDecimalNumber(decimal: amount).int64Value, currency: currency)
            }
            pending.removeAll(keepingCapacity: true)
        }

        return replay
    }
}
