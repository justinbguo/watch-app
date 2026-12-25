import SwiftUI

/// Tap watches to add them up. The collector's own pick starts selected.
struct CollectionWorthView: View {
    let firstWatch: SampleWatchReference?
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: Set<String>

    private let watches: [SampleWatchReference]

    init(firstWatch: SampleWatchReference?, onContinue: @escaping () -> Void) {
        self.firstWatch = firstWatch
        self.onContinue = onContinue
        let samples = [
            SampleWatchCatalog.rolexSubmariner, SampleWatchCatalog.omegaSpeedmaster, SampleWatchCatalog.cartierSantos,
            SampleWatchCatalog.tudorBlackBay58, SampleWatchCatalog.grandSeikoSnowflake, SampleWatchCatalog.jlcReverso
        ]
        let first = firstWatch.map { [$0] } ?? []
        watches = Array((first + samples.filter { $0.id != firstWatch?.id }).prefix(6))
        _selected = State(initialValue: Set(first.map(\.id)))
    }

    private var totalCents: Int {
        watches.filter { selected.contains($0.id) }.reduce(0) { $0 + $1.estimatedMarketValueCents }
    }

    var body: some View {
        OnboardingStagePage {
            VStack(spacing: AppTheme.Space.md) {
                VStack(spacing: 2) {
                    Text(CurrencyMath.formatUSD(cents: totalCents))
                        .font(AppTheme.Typography.mono(size: 48, weight: .bold))
                        .tracking(AppTheme.Tracking.hero)
                        .contentTransition(.numericText(value: Double(totalCents)))
                        .foregroundStyle(AppTheme.WatchStage.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityIdentifier("worth-total")
                    Text(OnboardingCopy.estimateLabel)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.WatchStage.ink.opacity(0.7))
                }
                Grid(horizontalSpacing: AppTheme.Space.xs, verticalSpacing: AppTheme.Space.xs) {
                    ForEach(0..<2, id: \.self) { row in
                        GridRow {
                            ForEach(watches[(row * 3)..<(row * 3 + 3)]) { tile($0) }
                        }
                    }
                }
            }
            .padding(.horizontal, AppTheme.Space.lg)
        } sheet: {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                OnboardingSheetHeader(
                    title: OnboardingCopy.worthTitle,
                    subtitle: OnboardingCopy.worthSubtitle,
                    titleID: "worth-title"
                )
                HairlineDivider()
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.xs) {
                        Text(OnboardingCopy.marketFigure)
                            .font(AppTheme.Typography.mono(size: 20, weight: .bold))
                            .tracking(AppTheme.Tracking.numeric)
                            .foregroundStyle(AppTheme.Color.accent)
                        Text(OnboardingCopy.marketDetail)
                            .font(AppTheme.Typography.feedMeta)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                    }
                    Text(OnboardingCopy.marketSource)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
        } footer: {
            PrimaryButton(title: "Continue", accessibilityID: "worth-continue", action: onContinue)
        }
    }

    private func tile(_ watch: SampleWatchReference) -> some View {
        let isSelected = selected.contains(watch.id)
        return Button {
            toggle(watch)
        } label: {
            VStack(spacing: AppTheme.Space.xxs) {
                CatalogWatchArtwork(sample: watch, size: 84)
                    .environment(\.colorScheme, .dark)
                    .scaleEffect(isSelected || reduceMotion ? 1 : 0.9)
                Text(CurrencyMath.formatUSD(cents: watch.estimatedMarketValueCents))
                    .font(AppTheme.Typography.mono(size: 13, weight: .medium))
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.WatchStage.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(.vertical, AppTheme.Space.xs)
            .frame(maxWidth: .infinity)
            .opacity(isSelected ? 1 : 0.6)
            .background(
                AppTheme.WatchStage.ink.opacity(isSelected ? 0.18 : 0.06),
                in: RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
            )
            .overlay(alignment: .topTrailing) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "plus")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppTheme.WatchStage.ink.opacity(isSelected ? 1 : 0.6))
                    .frame(width: 18, height: 18)
                    .padding(AppTheme.Space.xs)
            }
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityLabel("\(watch.displayName), \(CurrencyMath.formatUSD(cents: watch.estimatedMarketValueCents))")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("worth-\(watch.id)")
    }

    private func toggle(_ watch: SampleWatchReference) {
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.morph, reduceMotion: reduceMotion)) {
            if selected.remove(watch.id) == nil {
                selected.insert(watch.id)
                Haptics.mediumImpact()
            } else {
                Haptics.lightImpact()
            }
        }
    }
}

/// Three example alerts. Each one draws its price line, then lands as a notification.
struct PriceAlertsView: View {
    var onContinue: () -> Void

    enum Example: String, CaseIterable, Identifiable {
        case buy = "Buy"
        case sell = "Sell"
        case deal = "Deal"

        var id: String { rawValue }

        var watch: SampleWatchReference {
            switch self {
            case .buy: return SampleWatchCatalog.omegaSpeedmaster
            case .sell: return SampleWatchCatalog.rolexSubmariner
            case .deal: return SampleWatchCatalog.tudorBlackBay58
            }
        }

        var title: String {
            switch self {
            case .buy: return "Time to buy"
            case .sell: return "Time to sell"
            case .deal: return "Deal spotted"
            }
        }

        var detail: String {
            let price = CurrencyMath.formatUSD(cents: watch.estimatedMarketValueCents)
            switch self {
            case .buy: return "\(watch.model) fell to your \(price) target."
            case .sell: return "\(watch.model) reached your \(price) target."
            case .deal: return "\(watch.model) is listed under \(price)."
            }
        }

        /// Heights from 0 (top) to 1 (bottom), ending at the target line.
        var line: [CGFloat] {
            switch self {
            case .buy: return [0.14, 0.24, 0.12, 0.34, 0.28, 0.50, 0.44, 0.66, 0.60, 0.78]
            case .sell: return [0.86, 0.74, 0.80, 0.60, 0.66, 0.46, 0.52, 0.34, 0.38, 0.22]
            case .deal: return [0.34, 0.30, 0.38, 0.32, 0.36, 0.30, 0.37, 0.33, 0.36, 0.78]
            }
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var example = Example.buy
    @State private var drawn: CGFloat = 0
    @State private var hasLanded = false

    private var isStill: Bool { reduceMotion || LaunchConfiguration.isUITestMode }

    var body: some View {
        OnboardingStagePage {
            VStack(spacing: AppTheme.Space.lg) {
                picker
                notification
                    .opacity(hasLanded ? 1 : 0)
                    .offset(y: hasLanded || isStill ? 0 : -28)
                    .scaleEffect(hasLanded || isStill ? 1 : 0.95)
                chart
            }
            .padding(.horizontal, AppTheme.Space.lg)
        } sheet: {
            OnboardingSheetHeader(
                title: OnboardingCopy.alertsTitle,
                subtitle: OnboardingCopy.alertsSubtitle,
                titleID: "alerts-title"
            )
        } footer: {
            PrimaryButton(title: "Continue", accessibilityID: "alerts-continue", action: onContinue)
        }
        .task(id: example) { await play() }
    }

    private var picker: some View {
        HStack(spacing: AppTheme.Space.xs) {
            ForEach(Example.allCases) { item in
                let isSelected = item == example
                Button {
                    Haptics.selection()
                    example = item
                } label: {
                    Text(item.rawValue)
                        .font(AppTheme.Typography.watchRowTitle)
                        .foregroundStyle(isSelected ? AppTheme.WatchStage.edge : AppTheme.WatchStage.ink)
                        .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.minimum)
                        .background(AppTheme.WatchStage.ink.opacity(isSelected ? 1 : 0.1), in: Capsule())
                }
                .buttonStyle(TactileButtonStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("alerts-\(item.rawValue.lowercased())")
            }
        }
    }

    private var notification: some View {
        HStack(spacing: AppTheme.Space.sm) {
            CatalogWatchArtwork(sample: example.watch, size: 52)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(example.title)
                        .font(AppTheme.Typography.watchRowTitle)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                    Spacer(minLength: AppTheme.Space.xs)
                    Text("Example")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                Text(example.detail)
                    .font(AppTheme.Typography.feedMeta)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(AppTheme.Space.sm)
        .background(AppTheme.Color.surface, in: RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
        .shadow(color: .black.opacity(0.3), radius: 16, y: 10)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("alerts-notification")
    }

    private var chart: some View {
        GeometryReader { proxy in
            let points = example.line.enumerated().map { index, y in
                CGPoint(
                    x: proxy.size.width * CGFloat(index) / CGFloat(example.line.count - 1),
                    y: proxy.size.height * y
                )
            }
            ZStack {
                Path { path in
                    let y = points.last?.y ?? 0
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: proxy.size.width, y: y))
                }
                .stroke(AppTheme.WatchStage.ink.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [4, 5]))
                Path { $0.addLines(points) }
                    .trim(from: 0, to: drawn)
                    .stroke(AppTheme.WatchStage.ink, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                if let end = points.last {
                    Circle()
                        .fill(AppTheme.WatchStage.ink)
                        .frame(width: 14, height: 14)
                        .scaleEffect(hasLanded || isStill ? 1 : 0.5)
                        .opacity(hasLanded ? 1 : 0)
                        .position(end)
                }
            }
        }
        .frame(height: 120)
        .padding(.trailing, AppTheme.Space.xs)
        .accessibilityHidden(true)
    }

    private func play() async {
        hasLanded = false
        drawn = 0
        if !isStill {
            withAnimation(.easeInOut(duration: 0.9)) { drawn = 1 }
            for tick in 0..<6 {
                Haptics.tick(0.2 + 0.1 * Double(tick))
                try? await Task.sleep(for: .milliseconds(150))
                if Task.isCancelled { return }
            }
        }
        drawn = 1
        Haptics.success()
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.press, reduceMotion: reduceMotion)) { hasLanded = true }
    }
}

/// A stack of sample posts to swipe and like.
struct CommunityView: View {
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var liked: Set<UUID> = []
    @State private var drag: CGSize = .zero

    private let posts = FeedSeed.posts()

    var body: some View {
        OnboardingStagePage {
            ZStack {
                ForEach((0..<3).reversed(), id: \.self) { depth in
                    let post = posts[(index + depth) % posts.count]
                    card(post)
                        .scaleEffect(1 - CGFloat(depth) * 0.06, anchor: .bottom)
                        .offset(y: CGFloat(depth) * 14)
                        .opacity(depth == 2 ? 0.5 : 1)
                        .offset(depth == 0 ? drag : .zero)
                        .rotationEffect(.degrees(depth == 0 && !reduceMotion ? Double(drag.width) / 24 : 0))
                        .allowsHitTesting(depth == 0)
                        .accessibilityHidden(depth != 0)
                        .id(post.id)
                }
            }
            .padding(.horizontal, AppTheme.Space.xl)
            .padding(.bottom, AppTheme.Space.lg)
            .gesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { drag = CGSize(width: $0.translation.width, height: 0) }
                    .onEnded { settle($0) }
            )
        } sheet: {
            OnboardingSheetHeader(
                title: OnboardingCopy.communityTitle,
                subtitle: OnboardingCopy.communitySubtitle,
                titleID: "community-title"
            )
        } footer: {
            PrimaryButton(title: "Continue", accessibilityID: "community-continue", action: onContinue)
        }
    }

    private func card(_ post: FeedPost) -> some View {
        let isLiked = liked.contains(post.id)
        let name = post.authorDisplayName ?? "Collector"
        return VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            HStack(spacing: AppTheme.Space.xs) {
                CollectorAvatar(name: name, size: 36)
                VStack(alignment: .leading, spacing: 0) {
                    Text(name)
                        .font(AppTheme.Typography.watchRowTitle)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                    Text("Sample post")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                Spacer(minLength: 0)
                Button {
                    like(post)
                } label: {
                    Image(systemName: isLiked ? "heart.fill" : "heart")
                        .font(.system(size: 22))
                        .foregroundStyle(isLiked ? AppTheme.Color.negative : AppTheme.Color.textPrimary)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                }
                .buttonStyle(QuietButtonStyle())
                .accessibilityLabel(isLiked ? "Unlike" : "Like")
                .accessibilityIdentifier("community-like")
            }
            if let watch = Self.watch(for: post) {
                CatalogWatchArtwork(sample: watch, size: 150)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, AppTheme.Space.xs)
                    .background(
                        AppTheme.Color.studioTile,
                        in: RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    )
                    .onTapGesture(count: 2) { if !isLiked { like(post) } }
            }
            Text(post.description ?? "")
                .font(AppTheme.Typography.feedMeta)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(2, reservesSpace: true)
        }
        .padding(AppTheme.Space.sm)
        .background(AppTheme.Color.surface, in: RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
    }

    private static func watch(for post: FeedPost) -> SampleWatchReference? {
        SampleWatchCatalog.all.first { $0.displayName == post.watchName }
    }

    private func like(_ post: FeedPost) {
        withAnimation(AppTheme.Motion.press) {
            if liked.remove(post.id) == nil {
                liked.insert(post.id)
                Haptics.mediumImpact()
            } else {
                Haptics.lightImpact()
            }
        }
    }

    private func settle(_ value: DragGesture.Value) {
        let isFlung = abs(value.predictedEndTranslation.width) > 140
        guard isFlung else {
            withAnimation(AppTheme.Motion.snappy) { drag = .zero }
            return
        }
        Haptics.lightImpact()
        let direction: CGFloat = value.predictedEndTranslation.width > 0 ? 1 : -1
        withAnimation(.easeOut(duration: 0.18)) { drag = CGSize(width: direction * 480, height: 0) } completion: {
            drag = .zero
            withAnimation(AppTheme.Motion.snappy) { index += 1 }
        }
    }
}
