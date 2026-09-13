import Foundation

enum LedgerFileProtection {
    static func protectStore(at url: URL) throws {
        #if os(iOS)
        for suffix in ["", "-wal", "-shm", "-journal"] {
            var file = URL(filePath: url.path + suffix)
            guard FileManager.default.fileExists(atPath: file.path) else { continue }
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: file.path)
            try file.setResourceValues(excludedFromBackup)
        }
        #endif
    }

    static func writeRecovery(_ data: Data, to url: URL) throws {
        var directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        #if os(iOS)
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: directory.path)
        try directory.setResourceValues(excludedFromBackup)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: url, options: .atomic)
        #endif
    }

    #if os(iOS)
    private static var excludedFromBackup: URLResourceValues {
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        return values
    }
    #endif
}
