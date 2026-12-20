import SwiftUI

@main
struct WatchAppApp: App {
    @StateObject private var appState = AppState(service: StubSupabaseService())

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(appState)
                .tint(Tokens.Color.accent)
        }
    }
}
