import SwiftUI

/// Any question answered with one tap.
struct ChoiceQuestionView: View {
    let title: String
    var subtitle: String?
    let titleID: String
    let options: [OnboardingOption]
    let selectedID: String?
    let idPrefix: String
    var onSelect: (String) -> Void

    var body: some View {
        OnboardingStepPage(title: title, subtitle: subtitle, titleID: titleID) {
            OnboardingOptionList(options: options, selectedID: selectedID, idPrefix: idPrefix, onSelect: onSelect)
        } footer: {
            EmptyView()
        }
    }
}

/// A watch box that fills under the finger, one click per watch.
struct CollectionSizeView: View {
    let savedCount: Int?
    var onSave: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var count = 0

    private let columns = 5
    private var rows: Int { CollectionSize.slots / columns }

    var body: some View {
        OnboardingStepPage(
            title: OnboardingCopy.sizeTitle,
            subtitle: OnboardingCopy.sizeSubtitle,
            titleID: "size-title"
        ) {
            VStack(spacing: AppTheme.Space.md) {
                HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.xs) {
                    Text(CollectionSize.answer(count))
                        .font(AppTheme.Typography.moneyLarge)
                        .tracking(AppTheme.Tracking.hero)
                        .contentTransition(.numericText(value: Double(count)))
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .accessibilityIdentifier("size-count")
                    Text(count == 1 ? "watch" : "watches")
                        .font(AppTheme.Typography.title3)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                box
            }
            .frame(maxWidth: .infinity)
        } footer: {
            PrimaryButton(title: "Continue", accessibilityID: "size-save", isEnabled: count > 0) { onSave(count) }
            TextLinkButton(title: OnboardingCopy.sizeNone, accessibilityID: "size-none") { onSave(0) }
        }
        .onAppear { count = savedCount ?? 0 }
    }

    private var box: some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            ForEach(0..<rows, id: \.self) { row in
                GridRow {
                    ForEach(0..<columns, id: \.self) { column in
                        slot(row * columns + column)
                    }
                }
            }
        }
        .padding(AppTheme.Space.md)
        .background {
            ZStack {
                LinearGradient(
                    colors: [AppTheme.WatchBox.light, AppTheme.WatchBox.mid, AppTheme.WatchBox.dark],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RoundedRectangle(cornerRadius: AppTheme.Radius.lg - 6, style: .continuous)
                    .stroke(AppTheme.WatchBox.cushion.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                    .padding(6)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 14, y: 10)
        .overlay {
            GeometryReader { proxy in
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { fill(at: $0.location, in: proxy.size) }
                    )
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Watch box")
        .accessibilityValue("\(CollectionSize.answer(count)) watches")
        .accessibilityAdjustableAction { setCount(count + ($0 == .increment ? 1 : -1)) }
        .accessibilityIdentifier("size-box")
    }

    private func slot(_ index: Int) -> some View {
        let samples = SampleWatchCatalog.all
        let isFilled = index < count
        return RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
            .fill(isFilled ? AppTheme.WatchBox.cushion : AppTheme.WatchBox.slot.opacity(0.7))
            .aspectRatio(0.86, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    CatalogWatchArtwork(sample: samples[index % samples.count], size: proxy.size.height * 0.92)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }
                .opacity(isFilled ? 1 : 0)
                .scaleEffect(isFilled || reduceMotion ? 1 : 0.8)
            }
    }

    private func fill(at point: CGPoint, in size: CGSize) {
        let column = min(max(Int(point.x / size.width * CGFloat(columns)), 0), columns - 1)
        let row = min(max(Int(point.y / size.height * CGFloat(rows)), 0), rows - 1)
        setCount(row * columns + column + 1)
    }

    private func setCount(_ value: Int) {
        let next = min(max(value, 0), CollectionSize.slots)
        guard next != count else { return }
        Haptics.tick(0.35 + 0.65 * Double(next) / Double(CollectionSize.slots))
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion)) { count = next }
    }
}

/// A dive bezel that clicks once per price.
struct TrackedPricesView: View {
    let savedCount: Int?
    var onSave: (Int) -> Void

    /// Turn in degrees from the first count, kept inside the range so the bezel stops at each end.
    @State private var turn = 0.0
    @State private var lastAngle: Double?
    @State private var count = TrackedPrices.start

    private let size: CGFloat = 288

    var body: some View {
        OnboardingStepPage(
            title: OnboardingCopy.trackedTitle,
            subtitle: OnboardingCopy.trackedSubtitle,
            titleID: "tracked-title"
        ) {
            dial
                .frame(maxWidth: .infinity)
                .padding(.top, AppTheme.Space.md)
        } footer: {
            PrimaryButton(title: "Continue", accessibilityID: "tracked-save") { onSave(count) }
        }
        .onAppear { set(savedCount ?? TrackedPrices.start, clicks: false) }
    }

    private var dial: some View {
        ZStack {
            WatchDetailStage()
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.22), radius: 18, y: 12)
            bezel.rotationEffect(.degrees(turn))
            Circle()
                .fill(AppTheme.WatchStage.edge)
                .padding(46)
            Circle()
                .trim(from: 0, to: CGFloat(count) / CGFloat(TrackedPrices.range.upperBound))
                .stroke(AppTheme.WatchStage.ink, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(54)
                .animation(AppTheme.Motion.quick, value: count)
            VStack(spacing: 0) {
                Text(TrackedPrices.label(count))
                    .font(AppTheme.Typography.mono(size: 60, weight: .bold))
                    .tracking(AppTheme.Tracking.hero)
                    .contentTransition(.numericText(value: Double(count)))
                    .foregroundStyle(AppTheme.WatchStage.ink)
                Text(count == 1 ? "price" : "prices")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.WatchStage.ink.opacity(0.75))
            }
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let angle = atan2(value.location.y - size / 2, value.location.x - size / 2) * 180 / .pi
                    if let lastAngle { rotate(by: TrackedPrices.turn(from: lastAngle, to: angle)) }
                    lastAngle = angle
                }
                .onEnded { _ in
                    lastAngle = nil
                    withAnimation(AppTheme.Motion.snappy) { turn = degrees(for: count) }
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Prices to track")
        .accessibilityValue(TrackedPrices.label(count))
        .accessibilityAdjustableAction { set(count + ($0 == .increment ? 1 : -1), clicks: true) }
        .accessibilityIdentifier("tracked-dial")
    }

    private var bezel: some View {
        ZStack {
            ForEach(0..<60, id: \.self) { index in
                let isMajor = index % 5 == 0
                Capsule()
                    .fill(AppTheme.WatchStage.ink.opacity(isMajor ? 0.9 : 0.35))
                    .frame(width: isMajor ? 3 : 1.5, height: isMajor ? 18 : 10)
                    .offset(y: -size / 2 + 22)
                    .rotationEffect(.degrees(Double(index) * 6))
                    .opacity(index == 0 ? 0 : 1)
            }
            Image(systemName: "arrowtriangle.down.fill")
                .font(.system(size: 20))
                .foregroundStyle(AppTheme.WatchStage.ink)
                .offset(y: -size / 2 + 22)
        }
    }

    private func degrees(for count: Int) -> Double {
        Double(count - TrackedPrices.start) * TrackedPrices.degreesPerClick
    }

    private func rotate(by delta: Double) {
        let range = TrackedPrices.range
        turn = min(max(turn + delta, degrees(for: range.lowerBound)), degrees(for: range.upperBound))
        let next = TrackedPrices.start + Int((turn / TrackedPrices.degreesPerClick).rounded())
        guard next != count else { return }
        Haptics.tick(next % 5 == 0 ? 1 : 0.5)
        withAnimation(AppTheme.Motion.quick) { count = next }
    }

    private func set(_ value: Int, clicks: Bool) {
        count = min(max(value, TrackedPrices.range.lowerBound), TrackedPrices.range.upperBound)
        turn = degrees(for: count)
        if clicks { Haptics.tick() }
    }
}
