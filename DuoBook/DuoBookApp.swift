import SwiftUI

@main
struct DuoBookApp: App {
    @State private var model = LedgerWorkspaceModel(url: Self.storeURL)
    @State private var access = Self.makeAccess()

    var body: some Scene {
        WindowGroup {
            Group {
                if access.hasOpened {
                    WorkspaceView(model: model, access: access)
                        .privacySensitive()
                } else {
                    Color.clear
                }
            }
            .background {
                PrivacyCover(access: access, locked: !access.isUnlocked)
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            }
        }
    }

    private static func makeAccess() -> LedgerAccess {
        #if DEBUG && targetEnvironment(simulator)
        if testStore != nil { return LedgerAccess(defaults: nil) { _ in true } }
        #endif
        return LedgerAccess()
    }

    private static var storeURL: URL {
        #if DEBUG && targetEnvironment(simulator)
        if let testStore {
            return URL.temporaryDirectory.appending(path: "DuoBookTest-\(testStore).store")
        }
        #endif
        return URL.applicationSupportDirectory.appending(path: "DuoBookLedger.store")
    }

    #if DEBUG && targetEnvironment(simulator)
    private static var testStore: UUID? {
        ProcessInfo.processInfo.environment["DUOBOOK_TEST_STORE"].flatMap(UUID.init(uuidString:))
    }
    #endif
}
