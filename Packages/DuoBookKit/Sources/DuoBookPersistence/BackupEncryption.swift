import CommonCrypto
import CryptoKit
import Foundation
import Security

enum BackupEncryption {
    private static let magic = Data("DUOBOOK".utf8)
    private static let version: UInt8 = 1
    private static let saltSize = 16
    private static let sealedOverhead = 12 + 16
    static let maximumFileSize = 64 * 1024 * 1024

    static func seal(_ payload: Data, password: String) throws -> Data {
        let normalized = password.precomposedStringWithCanonicalMapping
        guard normalized.count >= 12, normalized.utf8.count <= 1024 else { throw LedgerRecoveryError.invalidPassword }
        guard payload.count <= maximumFileSize - magic.count - 1 - saltSize - sealedOverhead else {
            throw LedgerRecoveryError.fileTooLarge
        }
        var salt = Data(count: saltSize)
        let result = salt.withUnsafeMutableBytes { buffer in
            guard let address = buffer.baseAddress else { return errSecParam }
            return SecRandomCopyBytes(kSecRandomDefault, saltSize, address)
        }
        guard result == errSecSuccess else { throw LedgerRecoveryError.encryptionUnavailable }
        let header = magic + Data([version]) + salt
        let key = try deriveKey(password: normalized, salt: salt)
        let box = try AES.GCM.seal(payload, using: key, authenticating: header)
        guard let combined = box.combined else { throw LedgerRecoveryError.encryptionUnavailable }
        return header + combined
    }

    static func open(_ file: Data, password: String) throws -> Data {
        let headerSize = magic.count + 1 + saltSize
        guard file.count <= maximumFileSize else { throw LedgerRecoveryError.fileTooLarge }
        guard file.count >= headerSize + sealedOverhead, file.prefix(magic.count) == magic else {
            throw LedgerRecoveryError.invalidFile
        }
        guard file[file.index(file.startIndex, offsetBy: magic.count)] == version else {
            throw LedgerRecoveryError.unsupportedVersion
        }
        let normalized = password.precomposedStringWithCanonicalMapping
        guard !normalized.isEmpty, normalized.utf8.count <= 1024 else { throw LedgerRecoveryError.authenticationFailed }
        let header = Data(file.prefix(headerSize))
        let key = try deriveKey(password: normalized, salt: Data(header.suffix(saltSize)))
        do {
            let box = try AES.GCM.SealedBox(combined: file.dropFirst(headerSize))
            return try AES.GCM.open(box, using: key, authenticating: header)
        } catch {
            throw LedgerRecoveryError.authenticationFailed
        }
    }

    private static func deriveKey(password: String, salt: Data) throws -> SymmetricKey {
        let passwordBytes = Array(password.utf8)
        var derived = Data(count: 32)
        let result = passwordBytes.withUnsafeBytes { password in
            salt.withUnsafeBytes { salt in
                derived.withUnsafeMutableBytes { key in
                    CCKeyDerivationPBKDF(
                        CCPBKDFAlgorithm(kCCPBKDF2), password.bindMemory(to: Int8.self).baseAddress, password.count,
                        salt.bindMemory(to: UInt8.self).baseAddress, salt.count, CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                        600_000, key.bindMemory(to: UInt8.self).baseAddress, key.count
                    )
                }
            }
        }
        guard result == kCCSuccess else { throw LedgerRecoveryError.encryptionUnavailable }
        return SymmetricKey(data: derived)
    }
}
