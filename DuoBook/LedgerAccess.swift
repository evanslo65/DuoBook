import Foundation
import LocalAuthentication
import Observation

enum LedgerLockDelay: Int, CaseIterable, Identifiable {
    case immediate = 0
    case oneMinute = 60
    case fiveMinutes = 300
    case fifteenMinutes = 900

    var id: Self { self }
    var title: String {
        switch self {
        case .immediate: String(localized: "Immediately")
        case .oneMinute: String(localized: "After 1 minute")
        case .fiveMinutes: String(localized: "After 5 minutes")
        case .fifteenMinutes: String(localized: "After 15 minutes")
        }
    }
}

enum LedgerAccessError: LocalizedError {
    case unavailable, denied

    var errorDescription: String? {
        switch self {
        case .unavailable: String(localized: "Set a device passcode in Settings to unlock DuoBook.")
        case .denied: String(localized: "Authentication was canceled or could not be completed.")
        }
    }
}

@MainActor
@Observable
final class LedgerAccess {
    private static let delayKey = "duobook.backgroundLockDelay"
    private let defaults: UserDefaults?
    private let authenticate: @MainActor (String) async throws -> Bool
    private var backgroundedAt: ContinuousClock.Instant?
    private var generation = UUID()
    private(set) var delay: LedgerLockDelay
    private(set) var isUnlocked = false
    private(set) var hasOpened = false
    private(set) var isAuthenticating = false
    private(set) var unlockFailure: String?

    init(defaults: UserDefaults? = .standard, authenticate: @escaping @MainActor (String) async throws -> Bool = LedgerAccess.deviceOwner) {
        self.defaults = defaults
        self.authenticate = authenticate
        delay = LedgerLockDelay(rawValue: defaults?.integer(forKey: Self.delayKey) ?? 0) ?? .immediate
    }

    func unlock() async {
        guard !isUnlocked, !isAuthenticating, backgroundedAt == nil else { return }
        unlockFailure = nil
        do {
            try await verify(String(localized: "Unlock your DuoBook ledger"))
            isUnlocked = true
            hasOpened = true
        } catch {
            unlockFailure = (error as? LocalizedError)?.errorDescription ?? LedgerAccessError.denied.errorDescription
        }
    }

    func requireFreshAuthentication(_ reason: String) async throws {
        guard isUnlocked else { throw LedgerAccessError.denied }
        try await verify(reason)
    }

    func setDelay(_ delay: LedgerLockDelay) async throws {
        try await requireFreshAuthentication("Change DuoBook’s background lock")
        self.delay = delay
        defaults?.set(delay.rawValue, forKey: Self.delayKey)
    }

    func lock() {
        isUnlocked = false
        generation = UUID()
    }

    func background(at time: ContinuousClock.Instant = .now) {
        guard backgroundedAt == nil else { return }
        backgroundedAt = time
        generation = UUID()
        if delay == .immediate { lock() }
    }

    func resume(at time: ContinuousClock.Instant = .now) {
        if let backgroundedAt, backgroundedAt.duration(to: time) >= .seconds(delay.rawValue) { lock() }
        backgroundedAt = nil
    }

    private func verify(_ reason: String) async throws {
        guard !isAuthenticating, backgroundedAt == nil else { throw LedgerAccessError.denied }
        let generation = generation
        isAuthenticating = true
        defer { isAuthenticating = false }
        let verified = try await authenticate(reason)
        guard verified, generation == self.generation, backgroundedAt == nil else { throw LedgerAccessError.denied }
    }

    private static func deviceOwner(_ reason: String) async throws -> Bool {
        let context = LAContext()
        defer { context.invalidate() }
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else {
            throw LedgerAccessError.unavailable
        }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch {
            throw LedgerAccessError.denied
        }
    }
}
