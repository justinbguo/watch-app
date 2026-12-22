import SwiftUI
import UIKit

struct ScanTryView: View {
    let sample: SampleWatchReference
    var onScan: () -> Void

    var body: some View {
        WatchScanTryView(sample: sample, onIdentify: onScan)
    }
}

struct ScanIdentifyingView: View {
    let sample: SampleWatchReference
    var onFinished: () -> Void

    var body: some View {
        WatchScanIdentifyingView(sample: sample, onFinished: onFinished)
    }
}

struct ScanResultView: View {
    let sample: SampleWatchReference
    var onContinue: () -> Void

    var body: some View {
        WatchScanResultView(
            result: WatchScanCatalog.result(from: sample),
            onContinue: onContinue
        )
    }
}

/// Ready-to-identify onboarding sample. The watch stays fully visible, the
/// callout pulses unless Reduce Motion is on, and Identify sits in the dock.
struct WatchScanTryView: View {
    let sample: SampleWatchReference
    var onIdentify: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: AppTheme.Space.md) {
                OnboardingStepHeader(
                    title: "Try Identify",
                    subtitle: "We'll scan this \(sample.displayName) the way TimeBox reads a watch on the wrist.",
                    titleID: "scan-try-title",
                    alignment: .center,
                    textAlignment: .center
                )

                Spacer(minLength: AppTheme.Space.sm)

                WatchScanHeroArtwork(sample: sample, photoData: nil, size: AppTheme.Layout.scanTryHero)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("scan-viewfinder")

                WatchScanCalloutPill(isPulsing: pulse && !reduceMotion)
                    .padding(.top, AppTheme.Space.xs)

                Spacer(minLength: AppTheme.Space.sm)
            }
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.top, AppTheme.Space.lg)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingContinueFooter {
                PrimaryButton(title: "Identify", accessibilityID: "scan-watch", action: onIdentify)
            }
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.35).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

struct WatchScanCalloutPill: View {
    var isPulsing: Bool

    var body: some View {
        Text("Tap Identify to scan it")
            .font(AppTheme.Typography.captionEmphasis)
            .tracking(AppTheme.Tracking.tight)
            .foregroundStyle(AppTheme.Color.accent)
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.xs)
            .background(AppTheme.Color.accentMuted)
            .clipShape(Capsule())
            .scaleEffect(isPulsing ? 1.035 : 1)
            .opacity(isPulsing ? 1 : 0.88)
            .accessibilityIdentifier("scan-identify-callout")
    }
}

/// Compact identifying header, chart-sized shimmer, and three sequential steps.
struct WatchScanIdentifyingView: View {
    var sample: SampleWatchReference? = nil
    var photoData: Data? = nil
    var titleAccessibilityID: String = "scan-identifying-title"
    var continueAccessibilityID: String = "scan-identifying-continue"
    var containerAccessibilityID: String = "scan-identifying"
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var completedCount = 0
    @State private var finished = false

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            identifyingHeader

            WatchScanChartShimmer()
                .frame(height: AppTheme.Layout.scanChartHeight)
                .accessibilityIdentifier("scan-chart-shimmer")

            VStack(spacing: AppTheme.Space.sm) {
                ForEach(WatchScanIdentifyProgress.steps, id: \.rawValue) { step in
                    WatchScanIdentifyStepRow(
                        step: step,
                        phase: WatchScanIdentifyProgress.phase(for: step, completedCount: completedCount)
                    )
                }
            }

            Spacer(minLength: 0)

            if LaunchConfiguration.isUITestMode {
                PrimaryButton(
                    title: "Continue",
                    accessibilityID: continueAccessibilityID,
                    isEnabled: finished || LaunchConfiguration.isUITestMode,
                    action: finish
                )
            }
        }
        .padding(.horizontal, AppTheme.Space.lg)
        .padding(.top, AppTheme.Space.md)
        .padding(.bottom, AppTheme.Space.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: containerAccessibilityID)
        }
        .task {
            await animate()
        }
    }

    private var identifyingHeader: some View {
        HStack(alignment: .center, spacing: AppTheme.Space.sm) {
            WatchScanHeroArtwork(
                sample: sample,
                photoData: photoData,
                size: AppTheme.Layout.scanIdentifyThumb,
                fillsWidth: false
            )
            .frame(
                width: AppTheme.Layout.scanIdentifyThumb,
                height: AppTheme.Layout.scanIdentifyThumb
            )

            VStack(alignment: .leading, spacing: 2) {
                Text("Identifying")
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)
                    .accessibilityIdentifier(titleAccessibilityID)
                Text("Hang tight, this takes a second.")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func animate() async {
        completedCount = 0
        finished = false
        let delay = LaunchConfiguration.scanIdentifyingStageDelayNanoseconds
        for _ in WatchScanIdentifyProgress.steps {
            try? await Task.sleep(nanoseconds: delay)
            await MainActor.run {
                withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion) ?? AppTheme.Motion.snappy) {
                    completedCount = WatchScanIdentifyProgress.advancing(completedCount: completedCount)
                }
                Haptics.lightImpact()
            }
        }
        try? await Task.sleep(nanoseconds: LaunchConfiguration.scanIdentifyingHoldNanoseconds)
        await MainActor.run {
            finished = true
            Haptics.success()
            finish()
        }
    }

    private func finish() {
        onFinished()
    }
}

struct WatchScanIdentifyStepRow: View {
    let step: WatchScanIdentifyStep
    let phase: WatchScanIdentifyPhase

    var body: some View {
        HStack(spacing: AppTheme.Space.sm) {
            statusGlyph
            Text(step.title)
                .font(AppTheme.Typography.body)
                .foregroundStyle(phase == .pending ? AppTheme.Color.textSecondary : AppTheme.Color.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: AppTheme.Space.sm)
            Text(phase == .done ? "Done" : " ")
                .font(AppTheme.Typography.captionEmphasis)
                .foregroundStyle(AppTheme.Color.accent)
                .frame(minWidth: 40, alignment: .trailing)
                .opacity(phase == .done ? 1 : 0)
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.sm)
        .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.minimum, alignment: .leading)
        .tactileCard()
        .accessibilityIdentifier(step.accessibilityIdentifier)
        .accessibilityValue(phase == .done ? "Done" : (phase == .active ? "In progress" : "Waiting"))
    }

    @ViewBuilder
    private var statusGlyph: some View {
        ZStack {
            switch phase {
            case .done:
                Circle()
                    .fill(AppTheme.Color.accent)
                    .frame(width: 22, height: 22)
                Image(systemName: "checkmark")
                    .font(AppTheme.Typography.captionEmphasis)
                    .foregroundStyle(AppTheme.Color.buttonLabel)
            case .active:
                WatchScanDottedRing()
            case .pending:
                Circle()
                    .fill(AppTheme.Color.surfaceSecondary)
                    .frame(width: 22, height: 22)
            }
        }
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }
}

struct WatchScanDottedRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spinning = false

    var body: some View {
        Circle()
            .stroke(
                AppTheme.Color.accent,
                style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [1.6, 3.2])
            )
            .frame(width: 22, height: 22)
            .rotationEffect(.degrees(spinning && !reduceMotion ? 360 : 0))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) {
                    spinning = true
                }
            }
    }
}

/// Emerald left-to-right shimmer that occupies the same slot as the result chart.
struct WatchScanChartShimmer: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? 1 : 1 / 30, paused: reduceMotion)) { timeline in
            let cycle = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.35) / 1.35
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                        .fill(AppTheme.Color.surface)
                    RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                        .fill(AppTheme.Color.accentMuted.opacity(0.55))
                    if !reduceMotion {
                        LinearGradient(
                            colors: [
                                AppTheme.Color.accent.opacity(0),
                                AppTheme.Color.accent.opacity(0.28),
                                AppTheme.Color.emerald.opacity(0.42),
                                AppTheme.Color.accent.opacity(0.28),
                                AppTheme.Color.accent.opacity(0)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: max(width * 0.42, 72))
                        .offset(x: (width + 80) * cycle - 80)
                    }
                    skeletonChart
                        .padding(.horizontal, AppTheme.Space.md)
                        .padding(.vertical, AppTheme.Space.lg)
                }
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
            }
        }
        .tactileCard(cornerRadius: AppTheme.Radius.lg)
    }

    private var skeletonChart: some View {
        GeometryReader { proxy in
            Path { path in
                let height = proxy.size.height
                let width = proxy.size.width
                path.move(to: CGPoint(x: 0, y: height * 0.72))
                path.addCurve(
                    to: CGPoint(x: width, y: height * 0.38),
                    control1: CGPoint(x: width * 0.28, y: height * 0.18),
                    control2: CGPoint(x: width * 0.62, y: height * 0.92)
                )
            }
            .stroke(AppTheme.Color.accent.opacity(0.22), style: StrokeStyle(lineWidth: 2.25, lineCap: .round))
        }
    }
}

struct WatchScanResultView: View {
    let result: WatchScanResultModel
    var photoData: Data? = nil
    var continueTitle: String = "Continue"
    var continueAccessibilityID: String = "scan-result-continue"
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
                    .accessibilityIdentifier("scan-result-watch")

                    resultHeader

                    WatchScanPriceChart(values: result.historicalValues, selectedPoint: $selectedPoint)
                        .frame(height: AppTheme.Layout.scanChartHeight)
                        .accessibilityIdentifier("scan-result-chart")

                    SampleDataBadge()

                    attributeGrid

                    pricingTiers

                    aboutNote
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
            OnboardingContinueFooter {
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
            .contentTransition(.numericText())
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
        let frames = 18
        Task {
            for frame in 1...frames {
                let progress = Double(frame) / Double(frames)
                try? await Task.sleep(nanoseconds: UInt64((WatchScanOdometer.duration / Double(frames)) * 1_000_000_000))
                await MainActor.run {
                    withAnimation(AppTheme.Motion.quick) {
                        displayedCents = WatchScanOdometer.displayedCents(progress: progress, targetCents: target)
                    }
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

    var body: some View {
        Group {
            if let photoData, let image = UIImage(data: photoData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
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
