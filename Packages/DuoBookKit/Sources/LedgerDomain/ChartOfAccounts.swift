import FinancialCore

/// A validated chart snapshot for exactly one ledger.
public struct ChartOfAccounts: Sendable {
    public let ledgerID: LedgerID
    /// Each account precedes its parent, regardless of input order.
    public let accountsInRollupOrder: [LedgerAccount]
    private let accountsByID: [AccountID: LedgerAccount]

    public init(ledgerID: LedgerID, accounts: [LedgerAccount]) throws {
        var accountsByID: [AccountID: LedgerAccount] = [:]
        accountsByID.reserveCapacity(accounts.count)
        for account in accounts {
            guard account.ledgerID == ledgerID else {
                throw AccountValidationError.accountLedgerMismatch(
                    accountID: account.id, expected: ledgerID, actual: account.ledgerID
                )
            }
            if account.isCash {
                guard account.role == .posting, account.classification.type == .asset,
                      account.classification.normalSide == .debit else {
                    throw AccountValidationError.invalidCashAccount(account.id)
                }
            }
            guard accountsByID.updateValue(account, forKey: account.id) == nil else {
                throw AccountValidationError.duplicateAccount(account.id)
            }
        }

        self.accountsInRollupOrder = try Self.rollupOrder(accounts, indexedByID: accountsByID)
        self.ledgerID = ledgerID
        self.accountsByID = accountsByID
    }

    package func validateForeignAccounts(base: Currency) throws {
        for account in accountsInRollupOrder {
            guard let currency = account.currency, currency != base else { continue }
            guard Set([currency, base]) == Set([.usd, .twd]) else { throw FXError.unsupportedPair }
            guard account.role == .posting, account.isCash || account.classification == AccountClassification(type: .liability) else {
                throw FXError.invalidAccounts
            }
        }
    }

    /// Resolves a posting target using the ledger of the entry being validated.
    public func postingAccount(_ id: AccountID, in entryLedgerID: LedgerID) throws -> LedgerAccount {
        guard entryLedgerID == ledgerID else {
            throw AccountValidationError.postingLedgerMismatch(expected: ledgerID, actual: entryLedgerID)
        }
        guard let account = accountsByID[id] else {
            throw AccountValidationError.accountNotFound(id)
        }
        guard account.role == .posting else {
            throw AccountValidationError.groupAccountCannotReceivePostings(id)
        }
        return account
    }

    private static func rollupOrder(
        _ accounts: [LedgerAccount],
        indexedByID accountsByID: [AccountID: LedgerAccount]
    ) throws -> [LedgerAccount] {
        var validated: Set<AccountID> = []
        var parentsFirst: [LedgerAccount] = []
        parentsFirst.reserveCapacity(accounts.count)
        for account in accounts {
            var path: Set<AccountID> = []
            var childToParent: [LedgerAccount] = []
            var current = account
            while !validated.contains(current.id) {
                guard path.insert(current.id).inserted else {
                    throw AccountValidationError.hierarchyCycle(current.id)
                }
                childToParent.append(current)
                guard let parentID = current.parentID else { break }
                guard let parent = accountsByID[parentID] else {
                    throw AccountValidationError.missingParent(accountID: current.id, parentID: parentID)
                }
                current = parent
            }
            // Reuse the validated path when another account shares these ancestors.
            validated.formUnion(path)
            parentsFirst.append(contentsOf: childToParent.reversed())
        }
        return Array(parentsFirst.reversed())
    }
}
