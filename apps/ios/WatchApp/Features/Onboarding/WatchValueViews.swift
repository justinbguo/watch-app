import SwiftUI

/// The first useful result: what this watch is worth and how that moved over a year.
struct WatchRevealView: View {
    let sample: SampleWatchReference
    let intent: WatchIntent
    var onContinue: () -> Void

    @State private var scrubbed: PortfolioPoint?

    private let points: [PortfolioPoint]

    init(sample: SampleWatchReference, intent: WatchIntent, onContinue: @escaping () -> Void) {
        self.sample = sample
        self.intent = intent
        self.onContinue = onContinue
        points = sample.identification(confidence: sample.sampleConfidence).historicalSeries.map {
            PortfolioPoint(date: $0.date, valueCents: $0.valueCents)
        }
    }

    var body: some View {
        OnboardingStagePage {
            StageWatch(sample: sample)
        } sheet: {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(sample.displayName)
                        .font(AppTheme.Typography.title)
                        .tracking(AppTheme.Tracking.title)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("reveal-name")
                    value
                    Text(OnboardingCopy.yearChange(cents: yearChange, intent: intent))
                        .font(AppTheme.Typography.headline)
                        .foregroundStyle(
                            yearChange >= 0 || intent == .want ? AppTheme.Color.positive : AppTheme.Color.negative
                        )
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("reveal-change")
                    Text(caption)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("reveal-caption")
                }
                PortfolioChartView(
                    points: points,
                    height: AppTheme.Layout.onboardingChartHeight,
                    isNegative: PortfolioChartFormatting.isNegative(in: points),
                    selectedPoint: $scrubbed,
                    accessibilityID: "reveal-chart",
                    accessibilityLabel: "Sample value over the past year"
                )
                .padding(.horizontal, -AppTheme.Space.lg)
            }
        } footer: {
            PrimaryButton(
                title: OnboardingCopy.revealAction(intent),
                accessibilityID: "reveal-continue",
                action: onContinue
            )
        }
    }

    private var yearChange: Int { PortfolioChartFormatting.deltaCents(in: points, selected: nil) }

    @ViewBuilder
    private var value: some View {
        if let scrubbed {
            MoneyText(cents: scrubbed.valueCents, font: AppTheme.Typography.moneyLarge)
                .tracking(AppTheme.Tracking.hero)
        } else {
            WatchScanOdometerText(targetCents: sample.estimatedMarketValueCents)
                .accessibilityIdentifier("reveal-value")
        }
    }

    private var caption: String {
        if let scrubbed { return PortfolioChartFormatting.scrubDateLabel(scrubbed.date) }
        return OnboardingCopy.revealCaption
    }
}
