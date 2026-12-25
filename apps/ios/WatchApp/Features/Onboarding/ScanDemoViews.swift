import SwiftUI
import UIKit

struct WatchScanResultView: View {
    let result: WatchScanResultModel
    var photoData: Data? = nil
    var continueTitle: String = "Continue"
    var continueAccessibilityID: String = "scan-result-continue"
    /// Onboarding puts the watch on the green stage and labels the value as a sample.
    var isSample = false
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false
    @State private var selectedPoint: PortfolioPoint?

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                    WatchScanHeroArtwork(
                        sample: result.sample,
                        photoData: photoData,
                        size: AppTheme.Layout.scanResultHero,
                        style: result.artworkStyle,
                        brand: result.brand,
                        model: result.model,
                        reference: result.referenceNumber
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: AppTheme.Layout.scanResultHero)
                    .padding(.vertical, isSample ? AppTheme.Space.md : 0)
                    .background {
                        if isSample {
                            WatchDetailStage()
                                .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
                        }
                    }
                    .accessibilityIdentifier("scan-result-watch")

                    resultHeader

                    WatchScanPriceChart(values: result.historicalValues, selectedPoint: $selectedPoint)
                        .frame(height: AppTheme.Layout.scanChartHeight)
                        .accessibilityIdentifier("scan-result-chart")

                    aboutNote

                    attributeGrid

                    pricingTiers
                }
                .padding(.horizontal, AppTheme.Space.lg)
                .padding(.top, AppTheme.Space.md)
                .padding(.bottom, AppTheme.Space.md)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter(background: AppTheme.Color.canvas) {
                PrimaryButton(title: continueTitle, accessibilityID: continueAccessibilityID, action: onContinue)
            }
        }
        .opacity(revealed || reduceMotion ? 1 : 0.96)
        .scaleEffect(revealed || reduceMotion ? 1 : 0.985)
        .onAppear {
            withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion) ?? AppTheme.Motion.reveal) {
                revealed = true
            }
        }
    }

    private var resultHeader: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            Text(result.displayName)
                .font(AppTheme.Typography.title)
                .tracking(AppTheme.Tracking.title)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("scan-result-name")

            Text(result.referenceNumber)
                .font(AppTheme.Typography.mono(size: 14, weight: .medium))
                .monospacedDigit()
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(AppTheme.Color.textSecondary)

            WatchScanOdometerText(targetCents: result.estimatedMarketValueCents)
                .accessibilityIdentifier("scan-result-value")

            if isSample {
                Text(OnboardingCopy.revealCaption)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var attributeGrid: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: AppTheme.Space.sm),
                GridItem(.flexible(), spacing: AppTheme.Space.sm)
            ],
            spacing: AppTheme.Space.sm
        ) {
            ForEach(result.attributes) { attribute in
                WatchScanAttributePill(attribute: attribute)
            }
        }
        .accessibilityIdentifier("scan-result-attributes")
    }

    private var pricingTiers: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            Text("Pricing")
                .font(AppTheme.Typography.headline)
                .tracking(AppTheme.Tracking.headline)
                .foregroundStyle(AppTheme.Color.textPrimary)
            VStack(spacing: 0) {
                ForEach(Array(result.priceTiers.enumerated()), id: \.element.id) { index, tier in
                    HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.sm) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tier.title)
                                .font(AppTheme.Typography.headline)
                                .tracking(AppTheme.Tracking.headline)
                                .foregroundStyle(AppTheme.Color.textPrimary)
                            Text(tier.detail)
                                .font(AppTheme.Typography.caption)
                                .foregroundStyle(AppTheme.Color.textSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        Spacer(minLength: AppTheme.Space.sm)
                        Text(CurrencyMath.formatUSD(cents: tier.valueCents))
                            .font(AppTheme.Typography.scanAttributeValueMono)
                            .monospacedDigit()
                            .tracking(AppTheme.Tracking.numeric)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .padding(.vertical, AppTheme.Space.sm)
                    if index < result.priceTiers.count - 1 {
                        HairlineDivider()
                    }
                }
            }
            .padding(.horizontal, AppTheme.Space.md)
            .tactileCard()
        }
        .accessibilityIdentifier("scan-result-pricing")
    }

    private var aboutNote: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            Text("About")
                .font(AppTheme.Typography.headline)
                .tracking(AppTheme.Tracking.headline)
                .foregroundStyle(AppTheme.Color.textPrimary)
            Text(result.about)
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(AppTheme.Space.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tactileCard()
        .accessibilityIdentifier("scan-result-about")
    }
}

struct WatchScanAttributePill: View {
    let attribute: WatchScanAttribute

    var body: some View {
        HStack(alignment: .center, spacing: AppTheme.Space.sm) {
            Image(systemName: attribute.symbolName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppTheme.Color.accent)
                .frame(width: 18, height: 18)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(attribute.label)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .lineLimit(1)
                Text(attribute.value)
                    .font(attribute.usesMono ? AppTheme.Typography.scanAttributeValueMono : AppTheme.Typography.scanAttributeValue)
                    .tracking(attribute.usesMono ? AppTheme.Tracking.numeric : AppTheme.Tracking.tight)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, AppTheme.Space.sm)
        .padding(.vertical, AppTheme.Space.sm)
        .frame(maxWidth: .infinity, minHeight: AppTheme.Layout.scanAttributePillHeight, alignment: .leading)
        .tactileCard(cornerRadius: AppTheme.Radius.sm)
        .accessibilityIdentifier("scan-attribute-\(attribute.kind.rawValue)")
    }
}

struct WatchScanOdometerText: View {
    let targetCents: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var displayedCents = WatchScanOdometer.startCents
    @State private var landed = false

    var body: some View {
        Text(WatchScanOdometer.formattedUSD(cents: displayedCents))
            .font(AppTheme.Typography.moneyLarge)
            .monospacedDigit()
            .tracking(AppTheme.Tracking.hero)
            .foregroundStyle(AppTheme.Color.accent)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .onAppear(perform: roll)
            .accessibilityLabel(WatchScanOdometer.formattedUSD(cents: targetCents))
    }

    private func roll() {
        let target = WatchScanOdometer.clampedTarget(targetCents)
        if reduceMotion || LaunchConfiguration.isUITestMode {
            displayedCents = target
            return
        }
        displayedCents = WatchScanOdometer.startCents
        landed = false
        let frames = 36
        Task {
            for frame in 1...frames {
                let progress = Double(frame) / Double(frames)
                try? await Task.sleep(nanoseconds: UInt64((WatchScanOdometer.duration / Double(frames)) * 1_000_000_000))
                await MainActor.run {
                    displayedCents = WatchScanOdometer.displayedCents(progress: progress, targetCents: target)
                }
            }
            await MainActor.run {
                displayedCents = target
                if !landed {
                    landed = true
                    Haptics.mediumImpact()
                }
            }
        }
    }
}

struct WatchScanPriceChart: View {
    let values: [Int]
    @Binding var selectedPoint: PortfolioPoint?

    var body: some View {
        PortfolioChartView(
            points: chartPoints,
            height: AppTheme.Layout.scanChartHeight,
            isNegative: isNegative,
            selectedPoint: $selectedPoint,
            accessibilityID: "scan-result-chart-plot"
        )
        .padding(.horizontal, AppTheme.Space.xs)
        .padding(.vertical, AppTheme.Space.sm)
        .tactileCard(cornerRadius: AppTheme.Radius.lg)
    }

    private var chartPoints: [PortfolioPoint] {
        let now = Date()
        let calendar = Calendar(identifier: .gregorian)
        return values.enumerated().map { index, cents in
            let monthsAgo = max(values.count - 1 - index, 0)
            let date = calendar.date(byAdding: .month, value: -monthsAgo, to: now) ?? now
            return PortfolioPoint(date: date, valueCents: cents)
        }
    }

    private var isNegative: Bool {
        guard let first = values.first, let last = values.last else { return false }
        return last < first
    }
}

/// Full-watch hero that always scales to fit. Catalog PNGs and photos keep
/// the dial, case, and strap visible instead of filling a short crop.
struct WatchScanHeroArtwork: View {
    var sample: SampleWatchReference? = nil
    var photoData: Data? = nil
    var size: CGFloat
    var style: WatchArtworkStyle = .generic
    var brand: String? = nil
    var model: String? = nil
    var reference: String? = nil
    var fillsWidth: Bool = true
    /// Crops a photo to fill the frame instead of showing all of it.
    var fillsPhoto = false

    var body: some View {
        Group {
            if let photoData, let image = UIImage(data: photoData) {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: fillsPhoto ? .fill : .fit)
            } else if let sample {
                WatchArtworkView(sample: sample, size: size, presentation: .plain)
            } else {
                WatchArtworkView(
                    style: style,
                    reference: reference,
                    slug: nil,
                    brand: brand,
                    model: model,
                    size: size,
                    presentation: .plain
                )
            }
        }
        .frame(maxWidth: fillsWidth ? .infinity : size)
        .frame(width: fillsWidth ? nil : size, height: size)
        .accessibilityHidden(true)
    }
}
