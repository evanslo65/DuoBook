import Darwin
import DuoBookApplication
import FinancialCore
import Foundation

/// A versioned logical backup with JSON objects for charts, commands and drafts.
struct NativeLedgerExport: Codable, Sendable {
    struct Operation: Codable, Sendable {
        let id: UUID
        let revision: Int64
        let kind: String
        let recordedAt: Date
        let payloadVersion: Int
        let payload: StoredCommand
    }

    struct Draft: Codable, Sendable {
        let id: UUID
        let payload: StoredDraft
    }

    let format: String
    let version: Int
    let ledgerID: LedgerID
    let currency: String
    let chart: StoredChart
    let revision: Int64
    let operations: [Operation]
    let audit: [LedgerArchive.Audit]
    let drafts: [Draft]

    init(_ archive: LedgerArchive, chart: StoredChart) throws {
        format = "DuoBook"
        version = archive.version
        ledgerID = archive.ledgerID
        currency = archive.currency
        self.chart = chart
        revision = archive.revision
        operations = try archive.operations.map {
            try Operation(id: $0.id, revision: $0.revision, kind: $0.kind, recordedAt: $0.recordedAt,
                          payloadVersion: $0.payloadVersion, payload: StorageCodec.decode(StoredCommand.self, from: $0.payload))
        }
        audit = archive.audit
        drafts = try archive.drafts.map {
            try Draft(id: $0.id, payload: StorageCodec.decode(StoredDraft.self, from: $0.payload))
        }
    }

    func encode(maximumBytes: Int) throws -> Data {
        guard let portability = chart.portability,
              portability.sessions.reduce(0, { $0 + $1.rows.count }) > ImportSession.pageSize else {
            let data = try StorageCodec.encode(self)
            guard data.count <= maximumBytes else { throw LedgerRecoveryError.fileTooLarge }
            return data
        }

        // Each object starts with the usual Codable payload. Inject only fields withheld from that payload.
        let portabilityHeader = PortabilityHeader(
            profiles: portability.profiles, reconciliations: portability.reconciliations,
            storedSecurityStatements: portability.storedSecurityStatements
        )
        let chartHeader = ChartHeader(accounts: chart.accounts, names: chart.names, quotes: chart.quotes,
                                      planning: chart.planning)
        let file = try Self.openExportFile()
        defer { try? file.close() }
        var writer = JSONExportWriter(file: file, maximumBytes: maximumBytes)
        try writer.beginObject(ExportHeader(export: self))
        try writer.append(",\"chart\":")
        try writer.beginObject(chartHeader)
        try writer.append(",\"portability\":")
        try writer.beginObject(portabilityHeader)
        try writer.append(",\"sessions\":[")
        for (index, session) in portability.sessions.enumerated() {
            if index != 0 { try writer.append(",") }
            try writer.beginObject(session, omitImportRows: true)
            try writer.append(",\"rows\":[")
            for start in stride(from: 0, to: session.rows.count, by: ImportSession.pageSize) {
                if start != 0 { try writer.append(",") }
                try writer.appendRows(session, start: start)
            }
            try writer.append("]}")
        }
        try writer.append("]}}}")
        return try writer.contents()
    }

    private static func openExportFile() throws -> FileHandle {
        let manager = FileManager.default
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try manager.createDirectory(at: directory, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? manager.removeItem(at: directory) }

        let url = directory.appending(path: "Export.json")
        var attributes: [FileAttributeKey: Any] = [.posixPermissions: 0o600]
        #if os(iOS)
        attributes[.protectionKey] = FileProtectionType.complete
        #endif
        guard manager.createFile(atPath: url.path, contents: nil, attributes: attributes) else {
            throw CocoaError(.fileWriteUnknown)
        }
        let file = try FileHandle(forUpdating: url)
        do {
            // Keep the descriptor open but unlink the empty file before writing financial data.
            try manager.removeItem(at: url)
        } catch {
            try? file.close()
            throw error
        }
        return file
    }

    private struct ExportHeader: Encodable {
        let export: NativeLedgerExport

        private enum CodingKeys: String, CodingKey { case format, version, ledgerID, currency, revision, operations, audit, drafts }

        func encode(to encoder: any Encoder) throws {
            var values = encoder.container(keyedBy: CodingKeys.self)
            try values.encode(export.format, forKey: .format)
            try values.encode(export.version, forKey: .version)
            try values.encode(export.ledgerID, forKey: .ledgerID)
            try values.encode(export.currency, forKey: .currency)
            try values.encode(export.revision, forKey: .revision)
            try values.encode(export.operations, forKey: .operations)
            try values.encode(export.audit, forKey: .audit)
            try values.encode(export.drafts, forKey: .drafts)
        }
    }

    private struct ChartHeader: Encodable {
        let accounts: [StoredChart.Account]
        let names: [AccountID: String]?
        let quotes: [StoredChart.Quote]?
        let planning: WorkspacePlanning?
    }

    private struct PortabilityHeader: Encodable {
        let profiles: [ImportProfile]
        let reconciliations: [StatementReconciliation]
        let storedSecurityStatements: [SecurityReconciliation]?
    }

    func archive() throws -> LedgerArchive {
        guard format == "DuoBook" else { throw LedgerRecoveryError.invalidFile }
        guard version == 1 else { throw LedgerRecoveryError.unsupportedVersion }
        return try LedgerArchive(version: version, ledgerID: ledgerID, currency: currency,
                                 chart: StorageCodec.encode(chart), revision: revision, operations: operations.map {
            try LedgerArchive.Operation(id: $0.id, revision: $0.revision, kind: $0.kind,
                                        payload: StorageCodec.encode($0.payload), payloadVersion: $0.payloadVersion,
                                        recordedAt: $0.recordedAt)
        }, audit: audit, drafts: drafts.map {
            try LedgerArchive.Draft(id: $0.id, payload: StorageCodec.encode($0.payload))
        })
    }
}

private struct JSONExportWriter {
    let file: FileHandle
    let maximumBytes: Int
    private var count = 0

    init(file: FileHandle, maximumBytes: Int) {
        self.file = file
        self.maximumBytes = maximumBytes
    }

    func contents() throws -> Data {
        guard let address = mmap(nil, count, PROT_READ, MAP_PRIVATE, file.fileDescriptor, 0),
              address != MAP_FAILED else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        return Data(bytesNoCopy: address, count: count, deallocator: .unmap)
    }

    mutating func beginObject(_ object: some Encodable, omitImportRows: Bool = false) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        if omitImportRows, let key = ImportSession.omitRowsKey { encoder.userInfo[key] = true }
        let encoded = try encoder.encode(object)
        try append(encoded.dropLast())
    }

    mutating func appendRows(_ session: ImportSession, start: Int) throws {
        let end = min(start + ImportSession.pageSize, session.rows.count)
        let rows = try autoreleasepool {
            try StorageCodec.encode(session.rowsWithoutMatches(in: start..<end))
        }
        try append(rows.dropFirst().dropLast())
    }

    mutating func append(_ string: String) throws {
        try append(Data(string.utf8))
    }

    private mutating func append(_ bytes: Data) throws {
        guard bytes.count <= maximumBytes - count else { throw LedgerRecoveryError.fileTooLarge }
        try file.write(contentsOf: bytes)
        count += bytes.count
    }
}
