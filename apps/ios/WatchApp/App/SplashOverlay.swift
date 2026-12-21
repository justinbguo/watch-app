import SwiftUI

/// Full-bleed `#006039` launch overlay with the Soft Tuck TimeBox cube.
/// Holds briefly, then fades into the app so cold start never flashes white.
struct SplashOverlay<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var isVisible: Bool
    @State private var logoOpacity: Double = 1

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
        _isVisible = State(initialValue: !LaunchConfiguration.isUITestMode)
    }

    var body: some View {
        ZStack {
            content

            if isVisible {
                // Center LaunchLogo on the full screen so it pixel-matches
                // UILaunchScreen (`UIImageRespectsSafeAreaInsets` is false).
                ZStack {
                    Color("LaunchBackground")
                    Image("LaunchLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: AppTheme.Layout.splashLogo, height: AppTheme.Layout.splashLogo)
                        .opacity(logoOpacity)
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea()
            }
        }
        .onAppear(perform: reveal)
    }

    private func reveal() {
        guard isVisible else { return }
        let hold = LaunchConfiguration.splashHoldNanoseconds
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: hold)
            withAnimation(AppTheme.Motion.standard) {
                logoOpacity = 0
            }
            try? await Task.sleep(nanoseconds: 220_000_000)
            isVisible = false
        }
    }
}
