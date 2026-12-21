import SwiftUI

/// Full-bleed `#006039` launch overlay with the Soft Tuck TimeBox cube.
/// Holds briefly, then fades into the app so cold start never flashes white.
struct SplashOverlay<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var isVisible: Bool
    @State private var logoScale: CGFloat = 0.96
    @State private var logoOpacity: Double = 1

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
        _isVisible = State(initialValue: !LaunchConfiguration.isUITestMode)
    }

    var body: some View {
        ZStack {
            content

            if isVisible {
                Color("LaunchBackground")
                    .ignoresSafeArea()
                Image("LaunchLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: AppTheme.Layout.splashLogo, height: AppTheme.Layout.splashLogo)
                    .scaleEffect(logoScale)
                    .opacity(logoOpacity)
                    .accessibilityHidden(true)
            }
        }
        .onAppear(perform: reveal)
    }

    private func reveal() {
        guard isVisible else { return }
        withAnimation(AppTheme.Motion.quick) {
            logoScale = 1
        }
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
