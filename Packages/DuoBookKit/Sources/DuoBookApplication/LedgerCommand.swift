import FinancialCore
import LedgerDomain

public enum LedgerCommand: Equatable, Sendable {
    public enum Kind: String, Sendable {
        case post
        case opening
        case correction
        case fx
        case fxCorrection
    }

    case post(JournalEntry)
    case opening(OpeningPositions)
    case correction(JournalCorrection)
    case fx(FXTransaction)
    case fxCorrection(FXCorrection)

    public var operationID: OperationID {
        switch self {
        case .post(let entry): entry.operationID
        case .opening(let positions): positions.operationID
        case .correction(let correction): correction.operationID
        case .fx(let transaction): transaction.operationID
        case .fxCorrection(let correction): correction.operationID
        }
    }

    public var kind: Kind {
        switch self {
        case .post: .post
        case .opening: .opening
        case .correction: .correction
        case .fx: .fx
        case .fxCorrection: .fxCorrection
        }
    }

    package func apply(to ledger: InMemoryLedger) async throws -> LedgerCommit {
        switch self {
        case .post(let entry):
            let result = try await ledger.apply(entry)
            return LedgerCommit(revision: result.revision, entries: [result.entry])
        case .opening(let positions):
            let result = try await ledger.applyOpeningPositions(positions)
            return LedgerCommit(revision: result.revision, entries: [result.entry])
        case .fx(let transaction):
            let result = try await ledger.applyFX(transaction)
            return LedgerCommit(revision: result.revision, entries: [result.entry])
        case .fxCorrection(let correction):
            let result = try await ledger.applyFXCorrection(correction)
            var entries = [result.reversal]
            if let replacement = result.replacement { entries.append(replacement) }
            return LedgerCommit(revision: result.revision, entries: entries)
        case .correction(let correction):
            let result = try await ledger.applyCorrection(correction)
            var entries = [result.reversal]
            if let replacement = result.replacement { entries.append(replacement) }
            return LedgerCommit(revision: result.revision, entries: entries)
        }
    }
}
