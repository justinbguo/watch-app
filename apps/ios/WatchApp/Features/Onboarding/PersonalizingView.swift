import SwiftUI

/// A watch bezel lights up tick by tick while the collector's answers land under it. Then the paywall opens.
struct PersonalizingView: View {
    let watch: SampleWatchReference?
    let facts: [String]
    let stages: [String]
    let readyTitle: String
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var percent = 0

    private var isReady: Bool { percent >= 100 }
    private var status: String {
        isReady ? OnboardingCopy.readyStatus : stages[min(stages.count * percent / 100, stages.count - 1)]
    }
    /// Every answer has landed by 90%, so the ready state never moves the page.
    private func isShown(_ index: Int) -> Bool { percent * facts.count >= (index + 1) * 90 }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: AppTheme.Space.xxl) {
                    bezel
                    VStack(spacing: AppTheme.Space.xs) {
                        Text(isReady ? readyTitle : OnboardingCopy.personalizingTitle)
                            .font(AppTheme.Typography.stepTitle)
                            .tracking(AppTheme.Tracking.stepTitle)
                            .foregroundStyle(AppTheme.WatchStage.ink)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("personalizing-title")
                        Text(status)
                            .font(AppTheme.Typography.body)
                            .foregroundStyle(AppTheme.WatchStage.ink.opacity(0.7))
                    }
                    .multilineTextAlignment(.center)
                    .contentTransition(.opacity)
                    CenteredFlow(spacing: AppTheme.Space.xs) {
                        ForEach(Array(facts.enumerated()), id: \.offset) { index, fact in
                            chip(fact, isShown: isShown(index))
                        }
                    }
                }
                .padding(.horizontal, AppTheme.Space.lg)
                .padding(.vertical, AppTheme.Space.lg)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .task { await run() }
    }

    private var bezel: some View {
        let lit = percent * 60 / 100
        return ZStack {
            ForEach(0..<60, id: \.self) { tick in
                let isMajor = tick % 5 == 0
                Capsule()
                    .fill(AppTheme.WatchStage.ink)
                    .frame(width: isMajor ? 4 : 2, height: isMajor ? 18 : 10)
                    .frame(height: 280, alignment: .top)
                    .rotationEffect(.degrees(Double(tick) * 6))
                    .opacity(tick < lit ? 1 : 0.18)
            }
            if let watch {
                CatalogWatchArtwork(sample: watch, size: 196)
                    .environment(\.colorScheme, .dark)
                    .shadow(color: .black.opacity(0.45), radius: 16, y: 12)
                    .scaleEffect(reduceMotion ? 1 : isReady ? 1.08 : 0.94 + 0.06 * CGFloat(percent) / 100)
            }
        }
        .frame(width: 280, height: 280)
        .overlay(alignment: .bottom) {
            Text("\(percent)%")
                .font(AppTheme.Typography.mono(size: 20, weight: .bold))
                .foregroundStyle(AppTheme.WatchStage.ink)
                .offset(y: AppTheme.Space.xl)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress")
        .accessibilityValue("\(percent) percent")
    }

    private func chip(_ fact: String, isShown: Bool) -> some View {
        HStack(spacing: AppTheme.Space.xxs) {
            Image(systemName: "checkmark")
                .font(.system(size: 11, weight: .bold))
                .accessibilityHidden(true)
            Text(fact)
                .font(AppTheme.Typography.inter(size: 15, weight: .medium, relativeTo: .subheadline))
        }
        .foregroundStyle(AppTheme.WatchStage.ink)
        .padding(.horizontal, AppTheme.Space.sm)
        .padding(.vertical, AppTheme.Space.xs)
        .background(AppTheme.WatchStage.ink.opacity(0.12), in: Capsule())
        .scaleEffect(isShown || reduceMotion ? 1 : 0.6)
        .opacity(isShown ? 1 : 0)
        .animation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion), value: isShown)
        .accessibilityHidden(!isShown)
    }

    /// About 5 seconds. It pauses as each answer lands, so the ticks have a rhythm.
    private func run() async {
        let step = LaunchConfiguration.isUITestMode ? 10 : 1
        while percent < 100 {
            let landed = facts.indices.filter(isShown).count
            withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.quick, reduceMotion: reduceMotion)) {
                percent = min(percent + step, 100)
            }
            let isLanding = facts.indices.filter(isShown).count > landed
            if isLanding {
                Haptics.mediumImpact()
            } else if percent.isMultiple(of: 2) {
                Haptics.tick(0.2 + 0.6 * Double(percent) / 100)
            }
            try? await Task.sleep(for: .milliseconds(isLanding ? 260 : 34))
            if Task.isCancelled { return }
        }
        Haptics.success()
        try? await Task.sleep(for: .milliseconds(1_100))
        if !Task.isCancelled { onFinished() }
    }
}

/// Wraps its children onto centered rows.
private struct CenteredFlow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(width: proposal.width ?? .infinity, subviews: subviews)
        return CGSize(
            width: proposal.width ?? rows.map(\.width).max() ?? 0,
            height: rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(width: bounds.width, subviews: subviews) {
            var x = bounds.midX - row.width / 2
            for index in row.indices {
                let size = subviews[index].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            if let last = rows.last, last.width + spacing + size.width <= width {
                rows[rows.count - 1].width += spacing + size.width
                rows[rows.count - 1].height = max(last.height, size.height)
                rows[rows.count - 1].indices.append(index)
            } else {
                rows.append(Row(indices: [index], width: size.width, height: size.height))
            }
        }
        return rows
    }
}
