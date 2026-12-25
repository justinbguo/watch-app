import SwiftUI

/// Welcome. The stage shows the result the app produces: a watch and what it is worth.
struct HookView: View {
    let isSignedIn: Bool
    var onAppleSignIn: (String?) -> Void
    var onStart: () -> Void
    var onExploreDemo: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var appleFailed = false

    private static let watches = [
        SampleWatchCatalog.rolexSubmariner,
        SampleWatchCatalog.omegaSpeedmaster,
        SampleWatchCatalog.cartierSantos,
        SampleWatchCatalog.tudorBlackBay58,
        SampleWatchCatalog.apRoyalOak
    ]

    private var watch: SampleWatchReference { Self.watches[index] }

    var body: some View {
        OnboardingStagePage {
            VStack(spacing: AppTheme.Space.md) {
                Color.clear
                    .frame(maxHeight: AppTheme.Layout.onboardingStageWatch)
                    .overlay {
                        GeometryReader { proxy in
                            WatchArtworkView(sample: watch, size: proxy.size.height, presentation: .plain)
                                .frame(maxWidth: .infinity)
                                .shadow(color: .black.opacity(0.45), radius: 18, y: 14)
                                .id(watch.id)
                                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                        }
                    }
                VStack(spacing: 2) {
                    Text(watch.displayName)
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.WatchStage.ink.opacity(0.8))
                        .lineLimit(1)
                    Text(CurrencyMath.formatUSD(cents: watch.estimatedMarketValueCents))
                        .font(AppTheme.Typography.moneyLarge)
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.hero)
                        .foregroundStyle(AppTheme.WatchStage.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .contentTransition(.numericText(value: Double(watch.estimatedMarketValueCents)))
                    Text(OnboardingCopy.estimateLabel)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.WatchStage.ink.opacity(0.7))
                }
                .padding(.horizontal, AppTheme.Space.lg)
            }
            .accessibilityElement(children: .combine)
        } sheet: {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                Text(OnboardingCopy.hookTitle)
                    .font(AppTheme.Typography.display)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("hook-title")
                Text(OnboardingCopy.hookSubtitle)
                    .font(AppTheme.Typography.body)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        } footer: {
            if isSignedIn {
                PrimaryButton(title: OnboardingCopy.hookAction, accessibilityID: "hook-get-started", action: onStart)
            } else {
                if appleFailed {
                    Text(OnboardingCopy.appleFailed)
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.Color.negative)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, AppTheme.Space.xs)
                        .accessibilityIdentifier("hook-apple-error")
                }
                AppleSignInButton(onSignIn: onAppleSignIn, onFailure: { appleFailed = true })
                    .padding(.bottom, AppTheme.Space.xs)
                SecondaryButton(title: OnboardingCopy.hookNoAccount, accessibilityID: "hook-get-started", action: onStart)
            }
            TextLinkButton(title: OnboardingCopy.hookDemo, accessibilityID: "hook-explore-demo", action: onExploreDemo)
        }
        .task { await cycle() }
    }

    private func cycle() async {
        guard !reduceMotion, !LaunchConfiguration.isUITestMode else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled else { return }
            withAnimation(AppTheme.Motion.snappy) {
                index = (index + 1) % Self.watches.count
            }
        }
    }
}
