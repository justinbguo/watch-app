import SwiftUI

struct HookView: View {
    var onGetStarted: () -> Void
    var onExploreDemo: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                WatchShowcaseView(
                    samples: SampleWatchCatalog.showcaseSamples,
                    heroSize: AppTheme.Layout.onboardingHero
                )
                .padding(.top, 0)

                Text("See what your collection is worth")
                    .font(AppTheme.Typography.display)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)
                    .accessibilityIdentifier("hook-title")
                Text("Photograph a watch, confirm the reference, and start a private portfolio in under a minute.")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                    valueRow(
                        icon: StyleAIconName.collectionWatch,
                        title: "A private collection portfolio"
                    )
                    valueRow(
                        icon: StyleAIconName.priceChart,
                        title: "Market value over time"
                    )
                    valueRow(
                        icon: StyleAIconName.scannerCamera,
                        title: "Scan a watch in seconds"
                    )
                }
                .padding(.top, AppTheme.Space.xxs)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, AppTheme.Space.screenHorizontal)
            .padding(.top, AppTheme.Space.xs)
            .padding(.bottom, AppTheme.Space.sm)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaPadding(.top, AppTheme.Space.xs)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: AppTheme.Space.xs) {
                PrimaryButton(title: "Get Started", accessibilityID: "hook-get-started", action: onGetStarted)
                TextLinkButton(title: "Explore Demo Collection", accessibilityID: "hook-explore-demo", action: onExploreDemo)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, AppTheme.Space.screenHorizontal)
            .padding(.top, AppTheme.Space.xs)
            .padding(.bottom, AppTheme.Space.sm)
            .frame(maxWidth: .infinity)
            .background(AppTheme.Color.canvas)
        }
    }

    private func valueRow(icon: String, title: String) -> some View {
        HStack(alignment: .center, spacing: AppTheme.Space.sm) {
            StyleAIcon(name: icon, size: AppTheme.Layout.onboardingBenefitIcon)
            Text(title)
                .font(AppTheme.Typography.headline)
                .tracking(AppTheme.Tracking.headline)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.86)
            Spacer(minLength: 0)
        }
        .frame(minHeight: AppTheme.TapTarget.minimum, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
    }
}
