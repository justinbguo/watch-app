import SwiftUI

struct HookView: View {
    var onGetStarted: () -> Void
    var onExploreDemo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                    WatchShowcaseView(samples: SampleWatchCatalog.showcaseSamples)
                        .padding(.top, AppTheme.Space.sm)
                    Text("See what your collection is worth")
                        .font(AppTheme.Typography.display)
                        .tracking(AppTheme.Tracking.title)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("hook-title")
                    Text("Photograph a watch, confirm the reference, and start a private portfolio in under a minute.")
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(spacing: AppTheme.Space.sm) {
                        valueRow(
                            icon: StyleAIconName.collectionWatch,
                            title: "A private collection portfolio",
                            detail: "Every watch keeps cost, papers, and a running value."
                        )
                        valueRow(
                            icon: StyleAIconName.priceChart,
                            title: "Market value over time",
                            detail: "See whether a piece is holding, climbing, or cooling."
                        )
                        valueRow(
                            icon: StyleAIconName.scannerCamera,
                            title: "Scan a watch in seconds",
                            detail: "Point the camera, confirm the reference, and save it."
                        )
                    }
                }
            }
            PrimaryButton(title: "Get Started", accessibilityID: "hook-get-started", action: onGetStarted)
            TextLinkButton(title: "Explore Demo Collection", accessibilityID: "hook-explore-demo", action: onExploreDemo)
                .frame(maxWidth: .infinity)
        }
        .padding(AppTheme.Space.lg)
    }

    private func valueRow(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .center, spacing: AppTheme.Space.sm) {
            StyleAIcon(name: icon, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppTheme.Typography.headline)
                    .tracking(AppTheme.Tracking.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                Text(detail)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.sm)
        .tactileCard()
    }
}
