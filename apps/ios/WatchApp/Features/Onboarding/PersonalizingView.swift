import SwiftUI

/// Saves the collector's answers behind a ring that ticks up, then opens the paywall.
struct PersonalizingView: View {
    let watch: SampleWatchReference?
    let items: [String]
    let readyTitle: String
    var onStart: () -> Void
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var percent = 0

    private var isReady: Bool { percent >= 100 }
    private var doneCount: Int { items.count * percent / 100 }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: AppTheme.Space.xl) {
                    ring
                    Text(isReady ? readyTitle : OnboardingCopy.personalizingTitle)
                        .font(AppTheme.Typography.stepTitle)
                        .tracking(AppTheme.Tracking.title)
                        .foregroundStyle(AppTheme.WatchStage.ink)
                        .multilineTextAlignment(.center)
                        .contentTransition(.opacity)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("personalizing-title")
                    VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                        ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                            row(item, index: index)
                        }
                    }
                }
                .padding(.horizontal, AppTheme.Space.xl)
                .padding(.vertical, AppTheme.Space.lg)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .task { await run() }
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(AppTheme.WatchStage.ink.opacity(0.14), lineWidth: 8)
            Circle()
                .trim(from: 0, to: CGFloat(percent) / 100)
                .stroke(AppTheme.WatchStage.ink, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: AppTheme.Space.xs) {
                if let watch {
                    CatalogWatchArtwork(sample: watch, size: 128)
                        .environment(\.colorScheme, .dark)
                        .scaleEffect(isReady && !reduceMotion ? 1.06 : 1)
                }
                Text("\(percent)%")
                    .font(AppTheme.Typography.money)
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.WatchStage.ink)
            }
        }
        .frame(width: 232, height: 232)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress")
        .accessibilityValue("\(percent) percent")
    }

    private func row(_ item: String, index: Int) -> some View {
        let isDone = index < doneCount
        return HStack(spacing: AppTheme.Space.sm) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 22))
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
            Text(item)
                .font(AppTheme.Typography.body)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(AppTheme.WatchStage.ink)
        .opacity(isDone ? 1 : 0.6)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isDone ? "Done" : "In progress")
    }

    /// About 5 seconds. It slows before each finished line, so the ticks have a rhythm.
    private func run() async {
        onStart()
        let step = LaunchConfiguration.isUITestMode ? 10 : 2
        while percent < 100 {
            let isLineEnd = doneCount < items.count * min(percent + step, 100) / 100
            try? await Task.sleep(for: .milliseconds(isLineEnd ? 320 : 74))
            if Task.isCancelled { return }
            withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion)) {
                percent = min(percent + step, 100)
            }
            if isLineEnd {
                Haptics.mediumImpact()
            } else {
                Haptics.tick(0.2 + 0.6 * Double(percent) / 100)
            }
        }
        Haptics.success()
        try? await Task.sleep(for: .milliseconds(900))
        if !Task.isCancelled { onFinished() }
    }
}
