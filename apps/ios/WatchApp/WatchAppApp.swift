import SwiftUI

@main
struct WatchAppApp: App {
    @StateObject private var appState = AppState(service: LocalWatchAppService.makeForLaunch())

    init() {
        AppTheme.applyChrome()
        if LaunchConfiguration.isUITestMode {
            CollectionViewMode.resetForUITests()
        }
    }

    var body: some Scene {
        WindowGroup {
            SplashOverlay {
                RootView()
                    .environmentObject(appState)
                    .environment(\.watchPhoto, appState.watchPhoto)
                    .tint(AppTheme.Color.accent)
            }
        }
    }
}
