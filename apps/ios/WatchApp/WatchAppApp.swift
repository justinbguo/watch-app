import SwiftUI

@main
struct WatchAppApp: App {
    @StateObject private var appState = AppState(service: LocalWatchAppService.makeForLaunch())

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .tint(Tokens.Color.accent)
        }
    }
}
