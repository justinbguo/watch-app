import SwiftUI

struct WatchShowcaseView: View {
    var samples: [SampleWatchReference] = SampleWatchCatalog.showcaseSamples
    var heroSize: CGFloat = AppTheme.Layout.onboardingHero

    var body: some View {
        VStack(spacing: AppTheme.Space.sm) {
            if let hero = samples.first {
                WatchArtworkView(sample: hero, size: heroSize, presentation: .hero)
                    .frame(maxWidth: .infinity)
                    .frame(height: heroSize)
                    .accessibilityIdentifier("onboarding-hero-watch")
            }

            showcaseStrip
        }
        .frame(maxWidth: .infinity)
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "onboarding-watch-showcase")
        }
    }

    @ViewBuilder
    private var showcaseStrip: some View {
        let thumbs = Array(samples.dropFirst())
        if !thumbs.isEmpty {
            HStack(spacing: AppTheme.Space.xs) {
                ForEach(thumbs) { sample in
                    showcaseThumb(sample)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// Each thumb takes an equal share of the leftover width so five watches
    /// never force the parent `VStack` wider than the viewport.
    private func showcaseThumb(_ sample: SampleWatchReference) -> some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    let side = min(proxy.size.width, proxy.size.height)
                    WatchArtworkView(
                        sample: sample,
                        size: max(side, 1),
                        presentation: .plain
                    )
                    .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }
            .frame(maxWidth: .infinity)
    }
}

struct WatchHeroCard: View {
    let sampleID: String
    var size: CGFloat = 132

    var body: some View {
        if let sample = SampleWatchCatalog.reference(id: sampleID) {
            VStack(spacing: AppTheme.Space.sm) {
                WatchArtworkView(sample: sample, size: size, presentation: .hero)
                    .frame(maxWidth: .infinity)
                    .frame(height: size)
                Text(sample.displayName)
                    .font(AppTheme.Typography.captionEmphasis)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
