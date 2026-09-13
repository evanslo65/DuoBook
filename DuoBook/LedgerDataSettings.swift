import DuoBookPersistence
import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct WorkspaceSettings: View {
    let model: LedgerWorkspaceModel
    let access: LedgerAccess
    @Environment(\.dismiss) private var dismiss
    @State private var recoveryMode: RecoveryMode?
    @State private var showingPrototype = false
    @State private var showPlaintextWarning = false
    @State private var exportingJSON = false
    @State private var export: LedgerFile?
    @State private var exporting = false
    @State private var checking = false
    @State private var message: String?

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading) {
                HStack {
                    if recoveryMode != nil {
                        Button("Settings", systemImage: "chevron.left") { recoveryMode = nil }
                            .accessibilityIdentifier("settings.back")
                    }
                    Spacer()
                    Button("Done") { dismiss() }
                }
                Text(LocalizedStringKey(recoveryMode?.title ?? "Settings"))
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
            }
            .padding()

            if let recoveryMode {
                switch recoveryMode {
                case .importFiles:
                    WorkspaceImportView(model: model)
                case .reconcile:
                    WorkspaceReconciliationView(model: model)
                case .reconcileSecurities:
                    WorkspaceSecurityReconciliationView(model: model)
                case .reportExport:
                    WorkspaceReportExportView { period, format in
                        try await access.requireFreshAuthentication(String(localized: "Export plaintext financial statements"))
                        let data = try await model.reportExport(in: period, format: format)
                        guard access.isUnlocked else { throw LedgerAccessError.denied }
                        showExport(data, type: format.type, name: "DuoBook Financial Statements.\(format.rawValue)")
                    }
                case .backup, .restore, .restoreJSON, .prototypeMigration:
                    LedgerRecoveryView(model: model, access: access, mode: recoveryMode) {
                        self.recoveryMode = nil
                    }
                }
            } else {
                Form {
                    if let currency = model.book?.snapshot.baseCurrency {
                        LabeledContent("Ledger currency", value: currency.rawValue)
                        LabeledContent("Ledger time zone", value: "UTC")
                    }
                    security
                    if model.book != nil {
                        Section("Import and Reconciliation") {
                            Button("Import CSV or TSV") { recoveryMode = .importFiles }
                                .accessibilityIdentifier("portability.import")
                            Button("Reconcile Statements") { recoveryMode = .reconcile }
                                .accessibilityIdentifier("portability.reconcile")
                            if !model.planning.holdings.isEmpty {
                                Button("Reconcile Securities") { recoveryMode = .reconcileSecurities }
                            }
                        }
                    }
                    recovery
                    Section {
                        if model.book == nil {
                            Button("Preview Prototype Migration") { recoveryMode = .prototypeMigration }
                        }
                        Button("Open Prototype Ledger") { showingPrototype = true }
                    } footer: {
                        Text("Existing prototype records remain in their original store.")
                    }
                }
            }
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .confirmationDialog(exportingJSON ? LocalizedStringKey("Export a Plaintext Ledger Backup?") : "Export a Plaintext CSV?", isPresented: $showPlaintextWarning, titleVisibility: .visible) {
            Button("Authenticate and Export") {
                run {
                    let json = exportingJSON
                    try await access.requireFreshAuthentication(json ? String(localized: "Export a full plaintext ledger backup") : String(localized: "Export every posted journal line as plaintext CSV"))
                    let data = try await (json ? model.json() : model.csv())
                    guard access.isUnlocked else { throw LedgerAccessError.denied }
                    showExport(data, type: json ? .json : .commaSeparatedText, name: json ? "DuoBook Ledger.json" : "DuoBook Journal.csv")
                }
            }
        } message: {
            Text(exportingJSON
                 ? "Includes the entire current ledger, drafts, import evidence, and statement history. Anyone with the file can read it."
                 : "Includes every posted journal line, account name, and memo. Anyone with the exported file can read it.")
        }
        .fileExporter(isPresented: $exporting, document: export, contentType: export?.type ?? .data,
                      defaultFilename: export?.name) { result in
            export = nil
            if case .failure = result { message = "DuoBook could not export the file." }
        }
        .sheet(isPresented: $showingPrototype) {
            ContentView()
                .modelContainer(for: [Account.self, LedgerTransaction.self, JournalEntry.self])
                .environment(\.timeZone, .current)
                .safeAreaInset(edge: .bottom) {
                    Button("Close Prototype Ledger") { showingPrototype = false }
                        .buttonStyle(.bordered)
                        .padding()
                }
        }
        .onChange(of: access.isUnlocked) {
            if !access.isUnlocked {
                exporting = false
                export = nil
            }
        }
        .alert("Ledger", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    private var security: some View {
        Section("Security") {
            Menu {
                ForEach(LedgerLockDelay.allCases) { delay in
                    Button(delay.title) {
                        run { try await access.setDelay(delay) }
                    }
                }
            } label: {
                LabeledContent("Lock after leaving the app", value: access.delay.title)
            }
            Button("Lock Now") { access.lock() }
        }
    }

    private var recovery: some View {
        Section {
            if model.book != nil {
                Button("Export Journal CSV") {
                    exportingJSON = false
                    showPlaintextWarning = true
                }
                Button("Export Full Ledger JSON") {
                    exportingJSON = true
                    showPlaintextWarning = true
                }
                Button("Export Financial Statements") { recoveryMode = .reportExport }
                    .accessibilityIdentifier("portability.reportExport")
                Button("Create Encrypted Backup") { recoveryMode = .backup }
                WorkspaceActionButton(checking ? "Checking Ledger" : "Check Ledger Integrity") {
                    checking = true
                    defer { checking = false }
                    try await model.checkIntegrity()
                    message = "Journal, drafts, audit records, and financial statements passed integrity checks."
                }
            }
            Button("Restore Encrypted Backup") { recoveryMode = .restore }
                .accessibilityIdentifier("recovery.restore")
            Button("Restore Full Ledger JSON") { recoveryMode = .restoreJSON }
            if model.hasRecoveryCopy {
                WorkspaceActionButton("Export Latest Recovery Copy") {
                    try await access.requireFreshAuthentication(String(localized: "Export the pre-restore recovery copy"))
                    let copy = try await model.recoveryCopy()
                    guard access.isUnlocked else { throw LedgerAccessError.denied }
                    showExport(copy, type: .duoBookBackup, name: "DuoBook Before Restore.duobook")
                }
            }
        } header: {
            Text("Export and Recovery")
        } footer: {
            Text("A portable backup can restore the current ledger, drafts, and audit history on another device. Keep the password and backup somewhere you can recover them.")
        }
    }

    private func run(_ action: @escaping () async throws -> Void) {
        Task {
            do { try await action() } catch { message = workspaceMessage(error) }
        }
    }

    private func showExport(_ contents: Data, type: UTType, name: String) {
        export = LedgerFile(contents: contents, type: type, name: name)
        exporting = true
    }
}

private enum RecoveryMode {
    case backup, restore, restoreJSON, prototypeMigration, importFiles, reconcile, reconcileSecurities, reportExport

    var title: String {
        switch self {
        case .backup: "Encrypted Backup"
        case .restore: "Restore Backup"
        case .restoreJSON: "Restore Ledger JSON"
        case .prototypeMigration: "Prototype Migration"
        case .importFiles: "Import CSV or TSV"
        case .reconcile: "Reconcile Statements"
        case .reconcileSecurities: "Reconcile Securities"
        case .reportExport: "Export Statements"
        }
    }
}

private struct LedgerRecoveryView: View {
    let model: LedgerWorkspaceModel
    let access: LedgerAccess
    let mode: RecoveryMode
    let onRestored: () -> Void
    @State private var sourceTimeZone = ""
    @State private var acceptsHistoricalActivity = false
    @State private var password = ""
    @State private var confirmation = ""
    @State private var source: URL?
    @State private var importing = false
    @State private var plan: LedgerRestorePlan?
    @State private var confirmingRestore = false
    @State private var export: LedgerFile?
    @State private var exporting = false
    @State private var failure: String?
    @State private var succeeded = false

    var body: some View {
        Form {
            if mode == .backup {
                backup
            } else if let plan {
                restorePreview(plan)
            } else if mode == .prototypeMigration {
                migrationInput
            } else {
                restoreInput
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: mode == .restoreJSON ? [.json] : [.duoBookBackup, .data]) { result in
            switch result {
            case .success(let url): source = url
            case .failure: failure = "DuoBook could not open the selected file."
            }
        }
        .fileExporter(isPresented: $exporting, document: export, contentType: .duoBookBackup,
                      defaultFilename: export?.name) { result in
            export = nil
            if case .failure = result { failure = "DuoBook could not export the backup." }
        }
        .onChange(of: access.isUnlocked) {
            if !access.isUnlocked {
                password = ""
                confirmation = ""
                source = nil
                plan = nil
                importing = false
                exporting = false
                export = nil
                confirmingRestore = false
            }
        }
        .alert("Backup and Restore", isPresented: Binding(get: { failure != nil || succeeded }, set: {
            if !$0 { failure = nil; succeeded = false }
        })) {
            Button("OK") {
                if succeeded { onRestored() }
                failure = nil
                succeeded = false
            }
        } message: {
            if let failure {
                Text(String(localized: String.LocalizationValue(failure)))
            } else {
                Text("The restored ledger passed integrity checks and is ready to use.")
            }
        }
    }

    private var backup: some View {
        Section {
            SecureField("Backup password", text: $password).textContentType(.newPassword)
            SecureField("Confirm password", text: $confirmation).textContentType(.newPassword)
            WorkspaceActionButton("Authenticate and Create Backup") {
                try await access.requireFreshAuthentication(String(localized: "Create an encrypted DuoBook backup"))
                let chosenPassword = password
                password = ""
                confirmation = ""
                let data = try await model.backup(password: chosenPassword)
                guard access.isUnlocked else { throw LedgerAccessError.denied }
                export = LedgerFile(contents: data, type: .duoBookBackup, name: "DuoBook Backup.duobook")
                exporting = true
            }
            .disabled(password.count < 12 || password != confirmation)
        } footer: {
            Text("Use at least 12 characters. DuoBook does not keep this password. Losing it means losing access to this backup.")
        }
    }

    private var migrationInput: some View {
        Section {
            TextField("Original ledger time zone", text: $sourceTimeZone, prompt: Text("UTC or America/New_York"))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Toggle("Keep recorded postings without inferring opening balances", isOn: $acceptsHistoricalActivity)
            WorkspaceActionButton("Authenticate and Preview Migration") {
                let identifier = sourceTimeZone.trimmingCharacters(in: .whitespacesAndNewlines)
                guard let timeZone = TimeZone(identifier: identifier), acceptsHistoricalActivity else { return }
                try await access.requireFreshAuthentication(String(localized: "Preview your prototype ledger migration"))
                let prepared = try await model.preparePrototypeMigration(timeZone: timeZone)
                guard access.isUnlocked else { throw LedgerAccessError.denied }
                plan = prepared
            }
            .disabled(!acceptsHistoricalActivity || TimeZone(identifier: sourceTimeZone.trimmingCharacters(in: .whitespacesAndNewlines)) == nil)
        } footer: {
            Text("Use the time zone in which the source dates were recorded. DuoBook reads the prototype ledger and activates a verified copy only after confirmation.")
        }
    }

    private var restoreInput: some View {
        Section {
            Button(source == nil ? "Choose Backup File" : "Choose a Different File") { importing = true }
                .accessibilityIdentifier("recovery.choose")
            if let source {
                Text(source.lastPathComponent)
                SecureField(mode == .restoreJSON ? LocalizedStringKey("New recovery copy password") : "Backup password", text: $password)
                    .textContentType(mode == .restoreJSON ? .newPassword : .password)
                if mode == .restoreJSON {
                    SecureField("Confirm recovery copy password", text: $confirmation).textContentType(.newPassword)
                }
                WorkspaceActionButton("Authenticate and Verify Backup") {
                    let json = mode == .restoreJSON
                    try await access.requireFreshAuthentication(json ? String(localized: "Open and verify a DuoBook JSON backup") : String(localized: "Open and verify an encrypted DuoBook backup"))
                    let data = try await LedgerFile.readBackup(from: source)
                    let prepared = try await (json
                        ? model.prepareJSONRestore(data, recoveryPassword: password)
                        : model.prepareRestore(data, password: password))
                    guard access.isUnlocked else { throw LedgerAccessError.denied }
                    password = ""
                    confirmation = ""
                    plan = prepared
                }.disabled(mode == .restoreJSON ? (password.count < 12 || password != confirmation) : password.isEmpty)
            }
        } footer: {
            Text("You’ll review the verified backup before it makes any changes to this ledger.")
        }
    }

    private func restorePreview(_ plan: LedgerRestorePlan) -> some View {
        Section {
            LabeledContent("Currency", value: plan.currency.rawValue)
            LabeledContent("Accounts", value: plan.accountCount.formatted())
            LabeledContent("Posted entries", value: plan.entryCount.formatted())
            LabeledContent("Drafts", value: plan.draftCount.formatted())
            LabeledContent("Import sessions", value: plan.importCount.formatted())
            LabeledContent("Reconciliations", value: plan.reconciliationCount.formatted())
            Button(plan.replacesExistingLedger ? "Replace Current Ledger" : "Activate Restored Ledger",
                   role: plan.replacesExistingLedger ? .destructive : nil) {
                confirmingRestore = true
            }
        } header: {
            Text(mode == .prototypeMigration ? LocalizedStringKey("Verified Migration") : "Verified Backup")
        } footer: {
            if plan.replacesExistingLedger {
                Text("DuoBook encrypts a local recovery copy of the current ledger with the password you entered. Export it from Settings to keep it independently.")
            }
        }
        .confirmationDialog(plan.replacesExistingLedger ? LocalizedStringKey("Replace the current ledger?") : "Restore this ledger?",
                            isPresented: $confirmingRestore, titleVisibility: .visible) {
            Button("Authenticate and Restore", role: plan.replacesExistingLedger ? .destructive : nil) {
                Task {
                    do {
                        try await access.requireFreshAuthentication(String(localized: "Confirm restoration of your DuoBook ledger"))
                        try await model.restore(plan)
                        succeeded = true
                    } catch {
                        failure = workspaceMessage(error)
                    }
                }
            }
        }
    }
}

struct LedgerFile: FileDocument {
    static let readableContentTypes: [UTType] = [.duoBookBackup, .commaSeparatedText, .json, .pdf]
    let contents: Data
    let type: UTType
    let name: String

    init(contents: Data, type: UTType, name: String) {
        self.contents = contents
        self.type = type
        self.name = name
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw LedgerRecoveryError.invalidFile }
        self.init(contents: data, type: configuration.contentType, name: "")
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: contents)
    }

    nonisolated static func readBackup(from url: URL, limit: Int = SwiftDataLedgerRepository.maximumBackupFileSize) async throws -> Data {
        try await Task.detached {
            let accessible = url.startAccessingSecurityScopedResource()
            defer { if accessible { url.stopAccessingSecurityScopedResource() } }
            let metadata = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard metadata.isRegularFile == true else { throw LedgerRecoveryError.invalidFile }
            if let size = metadata.fileSize, size > limit { throw LedgerRecoveryError.fileTooLarge }
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            var contents = Data()
            while let chunk = try handle.read(upToCount: 64 * 1024), !chunk.isEmpty {
                guard chunk.count <= limit - contents.count else { throw LedgerRecoveryError.fileTooLarge }
                contents.append(chunk)
            }
            return contents
        }.value
    }
}

extension UTType {
    static let duoBookBackup = UTType(exportedAs: "com.evanslo.duobook.backup", conformingTo: .data)
}
