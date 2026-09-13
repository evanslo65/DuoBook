import Foundation

public enum LedgerRecoveryError: LocalizedError, Equatable, Sendable {
    case invalidPassword
    case invalidFile
    case unsupportedVersion
    case fileTooLarge
    case authenticationFailed
    case encryptionUnavailable
    case integrityFailed
    case wrongLedger
    case ledgerChanged

    public var errorDescription: String? {
        switch self {
        case .invalidPassword: "Use a backup password with at least 12 characters and no more than 1,024 UTF-8 bytes."
        case .invalidFile: "Choose a valid DuoBook backup file."
        case .unsupportedVersion: "This backup uses an unsupported version."
        case .fileTooLarge: "This backup exceeds the 64 MiB size limit."
        case .authenticationFailed: "The password is incorrect or the backup was damaged."
        case .encryptionUnavailable: "DuoBook could not encrypt the backup."
        case .integrityFailed: "The ledger did not pass integrity checks."
        case .wrongLedger: "The backup belongs to a different ledger."
        case .ledgerChanged: "The current ledger changed. Review the backup again before restoring."
        }
    }
}
