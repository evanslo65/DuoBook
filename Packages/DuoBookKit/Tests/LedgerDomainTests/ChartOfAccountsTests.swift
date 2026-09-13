import FinancialCore
import LedgerDomain
import Testing

struct ChartOfAccountsTests {
    @Test func resolvesPostingAccountsInAChartWithSharedAncestors() throws {
        let ledger = LedgerID()
        let root = account(in: ledger, role: .group)
        let subgroup = account(in: ledger, parentID: root.id, role: .group)
        let first = account(in: ledger, parentID: subgroup.id)
        let second = account(in: ledger, parentID: subgroup.id)
        let chart = try ChartOfAccounts(ledgerID: ledger, accounts: [second, first, subgroup, root])

        #expect(try chart.postingAccount(first.id, in: ledger) == first)
        #expect(try chart.postingAccount(second.id, in: ledger) == second)
    }

    @Test func rejectsSelfParent() {
        let ledger = LedgerID()
        let id = AccountID()
        let child = account(id: id, in: ledger, parentID: id, role: .group)

        #expect(throws: AccountValidationError.hierarchyCycle(id)) {
            try ChartOfAccounts(ledgerID: ledger, accounts: [child])
        }
    }

    @Test func rejectsACycleInADisconnectedBranch() {
        let ledger = LedgerID()
        let firstID = AccountID()
        let secondID = AccountID()
        let thirdID = AccountID()
        let first = account(id: firstID, in: ledger, parentID: secondID, role: .group)
        let second = account(id: secondID, in: ledger, parentID: thirdID, role: .group)
        let third = account(id: thirdID, in: ledger, parentID: firstID, role: .group)
        let root = account(in: ledger)

        #expect(throws: AccountValidationError.hierarchyCycle(firstID)) {
            try ChartOfAccounts(ledgerID: ledger, accounts: [root, first, second, third])
        }
    }

    @Test func rejectsAParentFromAnotherLedger() {
        let ledger = LedgerID()
        let otherLedger = LedgerID()
        let parent = account(in: otherLedger, role: .group)
        let child = account(in: ledger, parentID: parent.id)

        #expect(throws: AccountValidationError.accountLedgerMismatch(
            accountID: parent.id, expected: ledger, actual: otherLedger
        )) {
            try ChartOfAccounts(ledgerID: ledger, accounts: [child, parent])
        }
    }

    @Test func rejectsMissingParent() {
        let ledger = LedgerID()
        let parentID = AccountID()
        let child = account(in: ledger, parentID: parentID)

        #expect(throws: AccountValidationError.missingParent(accountID: child.id, parentID: parentID)) {
            try ChartOfAccounts(ledgerID: ledger, accounts: [child])
        }
    }

    @Test func rejectsDuplicateAccountIdentity() {
        let ledger = LedgerID()
        let original = account(in: ledger)
        let duplicate = account(id: original.id, in: ledger, role: .group)

        #expect(throws: AccountValidationError.duplicateAccount(original.id)) {
            try ChartOfAccounts(ledgerID: ledger, accounts: [original, duplicate])
        }
    }

    @Test func rejectsPostingWhenTheEntryBelongsToAnotherLedger() throws {
        let ledger = LedgerID()
        let otherLedger = LedgerID()
        let target = account(in: ledger)
        let chart = try ChartOfAccounts(ledgerID: ledger, accounts: [target])

        #expect(throws: AccountValidationError.postingLedgerMismatch(expected: ledger, actual: otherLedger)) {
            try chart.postingAccount(target.id, in: otherLedger)
        }
    }

    @Test func rejectsPostingToAGroupEvenIfItHasNoChildren() throws {
        let ledger = LedgerID()
        let group = account(in: ledger, role: .group)
        let chart = try ChartOfAccounts(ledgerID: ledger, accounts: [group])

        #expect(throws: AccountValidationError.groupAccountCannotReceivePostings(group.id)) {
            try chart.postingAccount(group.id, in: ledger)
        }
    }

    @Test func rejectsPostingToAnAccountOutsideTheChart() throws {
        let ledger = LedgerID()
        let foreignAccount = account(in: LedgerID())
        let chart = try ChartOfAccounts(ledgerID: ledger, accounts: [])

        #expect(throws: AccountValidationError.accountNotFound(foreignAccount.id)) {
            try chart.postingAccount(foreignAccount.id, in: ledger)
        }
    }

    private func account(
        id: AccountID = AccountID(),
        in ledgerID: LedgerID,
        parentID: AccountID? = nil,
        role: AccountRole = .posting
    ) -> LedgerAccount {
        LedgerAccount(
            id: id,
            ledgerID: ledgerID,
            classification: AccountClassification(type: .asset),
            role: role,
            parentID: parentID
        )
    }
}
