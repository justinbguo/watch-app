import SwiftUI

/// One hundred small dials stand for one hundred watch owners. The lit ones own as many as you.
struct CollectionSizeInsightView: View {
    let count: Int
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var active: OwnershipRank
    @State private var isLit = false

    private let own: OwnershipRank
    private let columns = 10

    init(count: Int, onContinue: @escaping () -> Void) {
        self.count = count
        self.onContinue = onContinue
        own = OwnershipRank.forCount(count)
        _active = State(initialValue: own)
    }

    var body: some View {
        OnboardingStagePage {
            VStack(spacing: AppTheme.Space.md) {
                VStack(spacing: AppTheme.Space.xxs) {
                    Text(active.headline)
                        .font(AppTheme.Typography.mono(size: 52, weight: .bold))
                        .tracking(AppTheme.Tracking.hero)
                        .contentTransition(.numericText(value: Double(active.percentTenths)))
                        .foregroundStyle(AppTheme.WatchStage.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .accessibilityIdentifier("size-insight-percent")
                    Text(active.caption)
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.WatchStage.ink.opacity(0.8))
                }
                owners
                ranks
            }
            .padding(.horizontal, AppTheme.Space.lg)
        } sheet: {
            VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                OnboardingSheetHeader(
                    title: active.title(isCollector: active == own),
                    subtitle: active.detail(isCollector: active == own),
                    titleID: "size-insight-title"
                )
                Text(OwnershipRank.source)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(minHeight: 150, alignment: .top)
        } footer: {
            PrimaryButton(title: "Continue", accessibilityID: "size-insight-continue", action: onContinue)
        }
        .onAppear {
            Haptics.success()
            isLit = true
        }
    }

    private var owners: some View {
        VStack(spacing: 6) {
            ForEach(0..<columns, id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(0..<columns, id: \.self) { column in
                        owner(row * columns + column)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(active.inOneHundred) of 100 watch owners")
    }

    private func owner(_ index: Int) -> some View {
        let isOn = (isLit || reduceMotion) && index < active.inOneHundred
        return ZStack {
            Circle().fill(AppTheme.WatchStage.ink.opacity(0.13))
            Circle().fill(AppTheme.StageTag.highlight)
                .opacity(isOn ? 1 : 0)
                .scaleEffect(isOn || reduceMotion ? 1 : 0.6)
            DialHands(hourDegrees: 305, minuteDegrees: 60)
                .foregroundStyle(isOn ? AppTheme.StageTag.ink : AppTheme.WatchStage.ink.opacity(0.35))
        }
        .frame(width: 18, height: 18)
        .animation(
            reduceMotion ? nil : AppTheme.Motion.snappy.delay(Double(index) * 0.008),
            value: isOn
        )
    }

    private var ranks: some View {
        HStack(spacing: AppTheme.Space.xxs) {
            ForEach(OwnershipRank.all) { rank in
                StageChip(
                    title: rank.label,
                    isSelected: rank == active,
                    accessibilityLabel: "\(rank.label) watches\(rank == own ? ", yours" : "")",
                    accessibilityID: "size-rank-\(rank.minimum)"
                ) {
                    withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion)) {
                        active = rank
                    }
                }
            }
        }
    }
}

/// Winds a dial through the time the collector's price checks add up to.
struct PriceTimeInsightView: View {
    let time: PriceCheckTime
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var seconds = 60
    @State private var hasWound = false

    private let size: CGFloat = 196

    var body: some View {
        OnboardingStagePage {
            VStack(spacing: AppTheme.Space.lg) {
                dial
                VStack(spacing: AppTheme.Space.xxs) {
                    Text(time.amount(secondsPerCheck: seconds))
                        .font(AppTheme.Typography.mono(size: 60, weight: .bold))
                        .tracking(AppTheme.Tracking.hero)
                        .contentTransition(.numericText(value: time.minutes(secondsPerCheck: seconds)))
                        .foregroundStyle(AppTheme.WatchStage.ink)
                        .accessibilityIdentifier("price-time-amount")
                    Text(time.unit(secondsPerCheck: seconds))
                        .font(AppTheme.Typography.title3)
                        .foregroundStyle(AppTheme.WatchStage.ink)
                    Text("\(time.sum), \(PriceCheckTime.pace(seconds)) each")
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.WatchStage.ink.opacity(0.8))
                        .multilineTextAlignment(.center)
                }
                HStack(spacing: AppTheme.Space.xs) {
                    ForEach(PriceCheckTime.secondsPerCheck, id: \.self) { option in
                        StageChip(
                            title: PriceCheckTime.pace(option),
                            isSelected: option == seconds,
                            accessibilityLabel: "\(PriceCheckTime.pace(option)) for each price",
                            accessibilityID: "price-time-\(option)"
                        ) {
                            withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion)) {
                                seconds = option
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, AppTheme.Space.lg)
        } sheet: {
            OnboardingSheetHeader(title: time.title, subtitle: PriceCheckTime.detail, titleID: "price-time-title")
        } footer: {
            PrimaryButton(title: "Continue", accessibilityID: "price-time-continue", action: onContinue)
        }
        .onAppear {
            Haptics.mediumImpact()
            withAnimation(reduceMotion ? nil : .easeOut(duration: 1.4)) { hasWound = true }
        }
    }

    private var dial: some View {
        let hours = time.minutes(secondsPerCheck: seconds) / 60
        return ZStack {
            Circle().fill(AppTheme.WatchStage.edge)
            ForEach(0..<60, id: \.self) { tick in
                let isMajor = tick % 5 == 0
                Capsule()
                    .fill(AppTheme.WatchStage.ink.opacity(isMajor ? 0.95 : 0.35))
                    .frame(width: isMajor ? 3 : 1.5, height: isMajor ? 14 : 7)
                    .frame(height: size - 18, alignment: .top)
                    .rotationEffect(.degrees(Double(tick) * 6))
            }
            DialHands(
                hourDegrees: hasWound ? wound(hours * 30) : 0,
                minuteDegrees: hasWound ? wound(hours * 360) : 0
            )
            .foregroundStyle(AppTheme.StageTag.highlight)
            .padding(24)
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.35), radius: 18, y: 12)
        .accessibilityHidden(true)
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
        OnboardingStagePage {
            VStack(spacing: AppTheme.Space.lg) {
                if let watch { StageWatch(sample: watch, maxHeight: 210) }
                VStack(spacing: AppTheme.Space.xs) {
                    ForEach(Array(plan.steps.enumerated()), id: \.element.id) { index, step in
                        HStack(spacing: AppTheme.Space.md) {
                            Text("\(index + 1)")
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
                        .background(
                            AppTheme.StageTag.fill,
                            in: RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                        )
                        .accessibilityElement(children: .combine)
                        .staggeredEntrance(index + 1)
                    }
                }
            }
            .padding(.horizontal, AppTheme.Space.lg)
        } sheet: {
            OnboardingSheetHeader(title: plan.title, subtitle: plan.detail, titleID: "goal-plan-title")
        } footer: {
            PrimaryButton(title: "Set it up", accessibilityID: "goal-plan-continue", action: onContinue)
        }
        .onAppear { Haptics.success() }
    }
}

/// A short choice on the green stage.
private struct StageChip: View {
    let title: String
    let isSelected: Bool
    let accessibilityLabel: String
    let accessibilityID: String
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Text(title)
                .font(AppTheme.Typography.mono(size: 14, weight: .bold))
                .foregroundStyle(isSelected ? AppTheme.StageTag.ink : AppTheme.WatchStage.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(isSelected ? AppTheme.StageTag.fill : AppTheme.WatchStage.ink.opacity(0.12), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(accessibilityID)
    }
}

/// Hour and minute hands, sized to the dial they sit in.
struct DialHands: View {
    var hourDegrees: Double
    var minuteDegrees: Double

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                hand(length: side * 0.26, width: max(side * 0.045, 1.5), side: side, degrees: hourDegrees)
                hand(length: side * 0.42, width: max(side * 0.028, 1.2), side: side, degrees: minuteDegrees)
                Circle().frame(width: side * 0.09, height: side * 0.09)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .accessibilityHidden(true)
    }

    private func hand(length: CGFloat, width: CGFloat, side: CGFloat, degrees: Double) -> some View {
        Capsule()
            .frame(width: width, height: length)
            .offset(y: -length / 2)
            .frame(width: side, height: side)
            .rotationEffect(.degrees(degrees))
    }
}
