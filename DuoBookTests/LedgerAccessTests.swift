import Testing
@testable import DuoBook

@MainActor
struct LedgerAccessTests {
    @Test func failedAuthenticationLeavesTheLedgerLockedAndFreshActionsRequireTheirOwnCheck() async throws {
        var attempts = 0
        let access = LedgerAccess(defaults: nil) { _ in
            attempts += 1
            return attempts == 2
        }
        await access.unlock()
        #expect(!access.isUnlocked)
        await access.unlock()
        #expect(access.isUnlocked)
        await #expect(throws: LedgerAccessError.self) { try await access.requireFreshAuthentication("Export") }
        #expect(attempts == 3)
        #expect(access.isUnlocked)
        access.background()
        #expect(!access.isUnlocked)
    }

    @Test func backgroundGraceUsesElapsedTimeAndCannotUnlockAnAlreadyLockedSession() async throws {
        let access = LedgerAccess(defaults: nil) { _ in true }
        await access.unlock()
        try await access.setDelay(.fiveMinutes)
        let now = ContinuousClock.now
        access.background(at: now)
        access.resume(at: now.advanced(by: .seconds(299)))
        #expect(access.isUnlocked)
        access.background(at: now)
        access.resume(at: now.advanced(by: .seconds(300)))
        #expect(!access.isUnlocked)
        access.resume(at: now)
        #expect(!access.isUnlocked)
    }
}
