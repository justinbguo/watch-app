import SwiftUI

struct HookView: View {
    var onGetStarted: () -> Void
    var onExploreDemo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                    WatchShowcaseView()
                        .padding(.top, AppTheme.Space.sm)
                    Text("See what your collection is worth")
                        .font(AppTheme.Typography.display)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("hook-title")
                    Text("Photograph a watch, confirm the reference, and start a private portfolio in under a minute.")
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            PrimaryButton(title: "Get Started", accessibilityID: "hook-get-started", action: onGetStarted)
            TextLinkButton(title: "Explore Demo Collection", accessibilityID: "hook-explore-demo", action: onExploreDemo)
                .frame(maxWidth: .infinity)
        }
        .padding(AppTheme.Space.lg)
    }
}
