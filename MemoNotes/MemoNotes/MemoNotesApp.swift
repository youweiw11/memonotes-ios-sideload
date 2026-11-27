import SwiftUI

@main
struct MemoNotesApp: App {
    @StateObject private var store = MemoStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
    }
}
