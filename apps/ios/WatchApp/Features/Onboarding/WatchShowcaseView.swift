import SwiftUI

struct WatchShowcaseView: View {
    var samples: [SampleWatchReference] = SampleWatchCatalog.showcaseSamples
    var heroSize: CGFloat = 168

    var body: some View {
        VStack(spacing: AppTheme.Space.md) {
            if let hero = samples.first {
                WatchArtworkView(sample: hero, size: heroSize, presentation: .hero)
                    .frame(maxWidth: 220)
                    .accessibilityIdentifier("onboarding-hero-watch")
            }

            HStack(spacing: AppTheme.Space.sm) {
                ForEach(samples.dropFirst()) { sample in
                    WatchArtworkView(sample: sample, size: 72, presentation: .plain)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("onboarding-watch-showcase")
    }
}

struct WatchHeroCard: View {
    let sampleID: String
    var size: CGFloat = 132

    var body: some View {
        if let sample = SampleWatchCatalog.reference(id: sampleID) {
            VStack(spacing: AppTheme.Space.sm) {
                WatchArtworkView(sample: sample, size: size, presentation: .hero)
                    .frame(maxWidth: 200)
                Text(sample.displayName)
                    .font(AppTheme.Typography.captionEmphasis)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
