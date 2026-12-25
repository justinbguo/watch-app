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
            Color.clear
                .frame(maxHeight: AppTheme.Layout.onboardingStageWatch)
                .overlay {
                    GeometryReader { proxy in
                        CatalogWatchArtwork(sample: sample, size: proxy.size.height)
                            .frame(maxWidth: .infinity)
                            .shadow(color: .black.opacity(0.45), radius: 18, y: 14)
                            .environment(\.colorScheme, .dark)
                    }
                }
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

/// Optional cost. The gain updates while the collector types.
struct PurchasePriceView: View {
    let sample: SampleWatchReference
    let savedCents: Int?
    var onSave: (Int) -> Void
    var onSkip: () -> Void

    @State private var text = ""
    @FocusState private var isFocused: Bool

    /// Whole dollars, so a comma decimal key can never change the amount.
    private var cents: Int? {
        guard let value = CurrencyMath.cents(fromDollarString: text), value > 0 else { return nil }
        return value
    }

    var body: some View {
        OnboardingStepPage(
            title: OnboardingCopy.priceTitle,
            subtitle: OnboardingCopy.priceSubtitle,
            titleID: "price-title"
        ) {
            VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                HStack(spacing: AppTheme.Space.xxs) {
                    Text("$")
                        .foregroundStyle(text.isEmpty ? AppTheme.Color.textTertiary : AppTheme.Color.textPrimary)
                        .accessibilityHidden(true)
                    TextField("0", text: $text)
                        .keyboardType(.numberPad)
                        .focused($isFocused)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .accessibilityLabel("Purchase price in dollars")
                        .accessibilityIdentifier("price-field")
                }
                .font(AppTheme.Typography.moneyLarge)
                .minimumScaleFactor(0.6)
                .tracking(AppTheme.Tracking.hero)
                .padding(.horizontal, AppTheme.Space.md)
                .padding(.vertical, AppTheme.Space.sm)
                .watchInputField(cornerRadius: AppTheme.Radius.md)

                Text(result ?? "\(sample.displayName) is worth \(CurrencyMath.formatUSD(cents: sample.estimatedMarketValueCents)).")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(resultColor)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("price-result")
            }
        } footer: {
            PrimaryButton(
                title: OnboardingCopy.priceAction,
                accessibilityID: "price-save",
                isEnabled: cents != nil
            ) {
                if let cents { onSave(cents) }
            }
            TextLinkButton(title: OnboardingCopy.priceSkip, accessibilityID: "price-skip", action: onSkip)
        }
        .onAppear {
            text = savedCents.map { grouped(CurrencyMath.fieldText(cents: $0)) } ?? ""
            isFocused = true
        }
        .onChange(of: text) { _, newValue in
            let formatted = grouped(newValue)
            if formatted != newValue { text = formatted }
        }
    }

    private var gainCents: Int? {
        cents.map { CurrencyMath.gainLossCents(valueCents: sample.estimatedMarketValueCents, costCents: $0) }
    }

    private var result: String? {
        gainCents.map(OnboardingCopy.priceResult(gainCents:))
    }

    private var resultColor: Color {
        guard let gainCents, gainCents != 0 else { return AppTheme.Color.textSecondary }
        return gainCents > 0 ? AppTheme.Color.positive : AppTheme.Color.negative
    }

    private func grouped(_ raw: String) -> String {
        guard let dollars = Int(raw.filter(\.isASCII).filter(\.isNumber).prefix(8)) else { return "" }
        return String(CurrencyMath.formatUSD(cents: dollars * 100).dropFirst())
    }
}
