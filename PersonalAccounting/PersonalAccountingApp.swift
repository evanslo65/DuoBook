import SwiftUI
import SwiftData

@main
struct PersonalAccountingApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [Account.self, LedgerTransaction.self, JournalEntry.self])
    }
}
