import SwiftUI

/// One hundred circles stand for one hundred collectors. The lit ones own as many watches as you.
struct CollectionSizeInsightView: View {
    let rank: OwnershipRank
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isLit = false

    private let columns = 10

    var body: some View {
        OnboardingShowcasePage(title: rank.title, titleID: "size-insight-title") {
            VStack(spacing: AppTheme.Space.xl) {
                Text("Top \(rank.percent)")
                    .font(AppTheme.Typography.mono(size: 52, weight: .bold))
                    .tracking(AppTheme.Tracking.hero)
                    .foregroundStyle(AppTheme.WatchStage.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("size-insight-percent")
                circles
                Text(rank.detail)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.WatchStage.ink.opacity(0.8))
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, AppTheme.Space.lg)
        } footer: {
            PrimaryButton(title: "Continue", accessibilityID: "size-insight-continue", action: onContinue)
        }
        .onAppear {
            Haptics.success()
            isLit = true
        }
    }

    private var circles: some View {
        VStack(spacing: 8) {
            ForEach(0..<columns, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(0..<columns, id: \.self) { column in
                        circle(row * columns + column)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func circle(_ index: Int) -> some View {
        let isOn = (isLit || reduceMotion) && index < rank.litCircles
        return Circle()
            .fill(isOn ? AppTheme.StageTag.highlight : AppTheme.WatchStage.ink.opacity(0.14))
            .frame(width: 20, height: 20)
            .animation(reduceMotion ? nil : AppTheme.Motion.snappy.delay(Double(index) * 0.008), value: isOn)
    }
}

/// Winds a dial through the time a year of price lookups adds up to.
struct PriceTimeInsightView: View {
    let time: PriceCheckTime
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasWound = false

    private let size: CGFloat = 220

    var body: some View {
        OnboardingShowcasePage(title: time.title, subtitle: PriceCheckTime.detail, titleID: "price-time-title") {
            VStack(spacing: AppTheme.Space.xl) {
                dial
                VStack(spacing: AppTheme.Space.xxs) {
                    Text(time.lookupsLabel)
                        .font(AppTheme.Typography.mono(size: 60, weight: .bold))
                        .tracking(AppTheme.Tracking.hero)
                        .accessibilityIdentifier("price-time-amount")
                    Text("price lookups a year")
                        .font(AppTheme.Typography.title3)
                    Text(time.assumption)
                        .font(AppTheme.Typography.callout)
                        .opacity(0.8)
                        .multilineTextAlignment(.center)
                        .padding(.top, AppTheme.Space.xs)
                }
                .foregroundStyle(AppTheme.WatchStage.ink)
            }
            .padding(.horizontal, AppTheme.Space.lg)
        } footer: {
            PrimaryButton(title: "Continue", accessibilityID: "price-time-continue", action: onContinue)
        }
        .onAppear {
            Haptics.mediumImpact()
            withAnimation(reduceMotion ? nil : .easeOut(duration: 1.4)) { hasWound = true }
        }
    }

    private var dial: some View {
        ZStack {
            Circle().fill(AppTheme.WatchStage.edge)
            ForEach(0..<60, id: \.self) { tick in
                let isMajor = tick % 5 == 0
                Capsule()
                    .fill(AppTheme.WatchStage.ink.opacity(isMajor ? 0.95 : 0.35))
                    .frame(width: isMajor ? 3 : 1.5, height: isMajor ? 14 : 7)
                    .frame(height: size - 18, alignment: .top)
                    .rotationEffect(.degrees(Double(tick) * 6))
            }
            Group {
                hand(length: 52, width: 7, degrees: hasWound ? wound(time.hours * 30) : 0)
                hand(length: 80, width: 4, degrees: hasWound ? wound(time.hours * 360) : 0)
                Circle().frame(width: 14, height: 14)
            }
            .foregroundStyle(AppTheme.StageTag.highlight)
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.35), radius: 18, y: 12)
        .accessibilityHidden(true)
    }

    private func hand(length: CGFloat, width: CGFloat, degrees: Double) -> some View {
        Capsule()
            .frame(width: width, height: length)
            .offset(y: -length / 2)
            .frame(width: size, height: size)
            .rotationEffect(.degrees(degrees))
    }

    /// Lands where the time does, after at most three full turns.
    private func wound(_ degrees: Double) -> Double {
        degrees.truncatingRemainder(dividingBy: 360) + 360 * min((degrees / 360).rounded(.down), 3)
    }
}

/// The steps Collection shows next, picked by the goal.
struct GoalPlanView: View {
    let plan: GoalPlan
    let watch: SampleWatchReference?
    var onContinue: () -> Void

    var body: some View {
        OnboardingShowcasePage(title: plan.title, subtitle: plan.detail, titleID: "goal-plan-title") {
            VStack(spacing: AppTheme.Space.xl) {
                if let watch { StageWatch(sample: watch, maxHeight: 260) }
                VStack(spacing: AppTheme.Space.xs) {
                    ForEach(Array(plan.steps.enumerated()), id: \.element.id) { index, step in
                        row(index + 1, step).staggeredEntrance(index + 1)
                    }
                }
            }
            .padding(.horizontal, AppTheme.Space.lg)
        } footer: {
            PrimaryButton(title: "Set it up", accessibilityID: "goal-plan-continue", action: onContinue)
        }
        .onAppear { Haptics.success() }
    }

    private func row(_ number: Int, _ step: SetupChecklist.Item) -> some View {
        HStack(spacing: AppTheme.Space.md) {
            Text("\(number)")
                .font(AppTheme.Typography.mono(size: 20, weight: .bold))
                .foregroundStyle(AppTheme.WatchStage.core)
            Text(step.title)
                .font(AppTheme.Typography.headline)
                .foregroundStyle(AppTheme.StageTag.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.sm)
        .frame(minHeight: 56)
        .background(AppTheme.StageTag.fill, in: RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
