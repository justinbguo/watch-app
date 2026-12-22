import SwiftUI

struct ScanTryView: View {
    let sample: SampleWatchReference
    var onScan: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
            VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                Text("Try this watch")
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)
                    .accessibilityIdentifier("scan-try-title")
                Text("Hold the \(sample.displayName) in the frame, then scan it the way you would a watch on the wrist.")
                    .font(AppTheme.Typography.body)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: AppTheme.Space.sm)

            ZStack {
                WatchArtworkView(sample: sample, size: 220, presentation: .hero)
                    .frame(maxWidth: 240)
                ViewfinderCorners()
                    .stroke(AppTheme.Color.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .padding(8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 280)
            .accessibilityIdentifier("scan-viewfinder")

            Spacer(minLength: AppTheme.Space.sm)

            PrimaryButton(title: "Scan watch", accessibilityID: "scan-watch", action: onScan)
        }
        .padding(AppTheme.Space.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct ScanIdentifyingView: View {
    let sample: SampleWatchReference
    var onFinished: () -> Void

    @State private var completedCount = 0
    @State private var sweep: CGFloat = -0.35
    @State private var finished = false

    private let stages = [
        "Identifying reference & dial",
        "Pulling live market comps",
        "Building value history"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
            Text("Identifying")
                .font(AppTheme.Typography.title)
                .tracking(AppTheme.Tracking.title)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
                .accessibilityIdentifier("scan-identifying-title")

            ZStack {
                WatchArtworkView(sample: sample, size: 220, presentation: .plain)
                    .frame(maxWidth: 240)
                GeometryReader { proxy in
                    LinearGradient(
                        colors: [
                            AppTheme.Color.accent.opacity(0),
                            AppTheme.Color.accent.opacity(0.55),
                            AppTheme.Color.accent.opacity(0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 28)
                    .offset(y: proxy.size.height * sweep)
                }
                .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 240)
            .clipped()

            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                ForEach(Array(stages.enumerated()), id: \.offset) { index, title in
                    HStack(spacing: AppTheme.Space.sm) {
                        ZStack {
                            Circle()
                                .stroke(AppTheme.Color.textSecondary, lineWidth: 2)
                                .frame(width: 22, height: 22)
                            if index < completedCount {
                                Circle()
                                    .fill(AppTheme.Color.accent)
                                    .frame(width: 22, height: 22)
                                Image(systemName: "checkmark")
                                    .font(AppTheme.Typography.captionEmphasis)
                                    .foregroundStyle(AppTheme.Color.buttonLabel)
                            }
                        }
                        Text(title)
                            .font(AppTheme.Typography.body)
                            .foregroundStyle(index < completedCount ? AppTheme.Color.textPrimary : AppTheme.Color.textSecondary)
                        Spacer()
                        if index < completedCount {
                            Text("Done")
                                .font(AppTheme.Typography.captionEmphasis)
                                .foregroundStyle(AppTheme.Color.accent)
                        }
                    }
                    .opacity(index <= completedCount ? 1 : 0.55)
                }
            }

            Spacer()

            PrimaryButton(
                title: "Continue",
                accessibilityID: "scan-identifying-continue",
                isEnabled: finished || LaunchConfiguration.isUITestMode,
                action: finish
            )
        }
        .padding(AppTheme.Space.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .task {
            await animate()
        }
        .onAppear {
            withAnimation(.easeInOut(duration: LaunchConfiguration.isUITestMode ? 0.45 : 1.6).repeatForever(autoreverses: true)) {
                sweep = 0.85
            }
        }
    }

    private func animate() async {
        completedCount = 0
        finished = false
        let delay = LaunchConfiguration.scanIdentifyingStageDelayNanoseconds
        for index in stages.indices {
            try? await Task.sleep(nanoseconds: delay)
            await MainActor.run {
                withAnimation(AppTheme.Motion.standard) {
                    completedCount = index + 1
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

struct ScanResultView: View {
    let sample: SampleWatchReference
    var onContinue: () -> Void

    private var identification: WatchIdentificationResult {
        sample.identification(confidence: sample.sampleConfidence)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                    WatchArtworkView(sample: sample, size: 168, presentation: .hero)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("scan-result-watch")

                    Text(sample.displayName)
                        .font(AppTheme.Typography.title)
                        .tracking(AppTheme.Tracking.title)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .accessibilityIdentifier("scan-result-name")

                    Text(sample.referenceNumber)
                        .font(AppTheme.Typography.mono(size: 14, weight: .medium))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textSecondary)

                    HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.sm) {
                        MoneyText(cents: sample.estimatedMarketValueCents, font: AppTheme.Typography.money)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        GainLossPill(cents: sample.change30dCents)
                        Text("30d")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    SparklineView(values: identification.historicalSeries.map(\.valueCents))
                        .frame(height: 72)
                        .accessibilityIdentifier("scan-result-chart")

                    SampleDataBadge()

                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: AppTheme.Space.sm),
                            GridItem(.flexible(), spacing: AppTheme.Space.sm)
                        ],
                        spacing: AppTheme.Space.sm
                    ) {
                        specTile(icon: StyleAIconName.priceTag, label: "Market Value", value: CurrencyMath.formatUSD(cents: sample.estimatedMarketValueCents), mono: true)
                        specTile(icon: StyleAIconName.gearMovement, label: "Movement", value: sample.movement, mono: false)
                        specTile(icon: StyleAIconName.rulerCase, label: "Case Size", value: sample.caseSize, mono: true)
                        specTile(
                            icon: StyleAIconName.shieldVerified,
                            label: "Confidence",
                            value: "\(Int((sample.sampleConfidence * 100).rounded()))%",
                            mono: true
                        )
                    }
                }
            }
            .scrollIndicators(.hidden)

            PrimaryButton(title: "Continue", accessibilityID: "scan-result-continue", action: onContinue)
        }
        .padding(AppTheme.Space.lg)
    }

    private func specTile(icon: String, label: String, value: String, mono: Bool) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            StyleAIcon(name: icon, size: 32)
            Text(label)
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.Color.textSecondary)
            Text(value)
                .font(mono ? AppTheme.Typography.mono(size: 14, weight: .medium) : AppTheme.Typography.headline)
                .tracking(mono ? AppTheme.Tracking.numeric : AppTheme.Tracking.tight)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .padding(AppTheme.Space.sm)
        .frame(maxWidth: .infinity, minHeight: 118, maxHeight: 118, alignment: .topLeading)
        .tactileCard()
    }
}

private struct ViewfinderCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let length: CGFloat = 28
        var path = Path()
        // Top left
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + length))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + length, y: rect.minY))
        // Top right
        path.move(to: CGPoint(x: rect.maxX - length, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + length))
        // Bottom right
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - length))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - length, y: rect.maxY))
        // Bottom left
        path.move(to: CGPoint(x: rect.minX + length, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - length))
        return path
    }
}
