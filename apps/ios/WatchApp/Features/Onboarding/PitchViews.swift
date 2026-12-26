import SwiftUI

/// Tap watches to add them up. A watch from the favorite brand starts selected.
struct CollectionWorthView: View {
    let favorite: SampleWatchReference?
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: Set<String>

    private let watches: [SampleWatchReference]

    init(favorite: SampleWatchReference?, onContinue: @escaping () -> Void) {
        self.favorite = favorite
        self.onContinue = onContinue
        let samples = [
            SampleWatchCatalog.rolexSubmariner, SampleWatchCatalog.omegaSpeedmaster, SampleWatchCatalog.cartierSantos,
            SampleWatchCatalog.tudorBlackBay58, SampleWatchCatalog.grandSeikoSnowflake, SampleWatchCatalog.jlcReverso
        ]
        let first = favorite.map { [$0] } ?? []
        watches = Array((first + samples.filter { $0.id != favorite?.id }).prefix(6))
        _selected = State(initialValue: Set(first.map(\.id)))
    }

    private var totalCents: Int {
        watches.filter { selected.contains($0.id) }.reduce(0) { $0 + $1.estimatedMarketValueCents }
    }

    var body: some View {
        OnboardingShowcasePage(
            title: OnboardingCopy.worthTitle,
            subtitle: OnboardingCopy.worthSubtitle,
            titleID: "worth-title"
        ) {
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
                market
            }
            .padding(.horizontal, AppTheme.Space.lg)
        } footer: {
            PrimaryButton(title: "Continue", accessibilityID: "worth-continue", action: onContinue)
        }
    }

    private var market: some View {
        VStack(spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.xs) {
                Text(OnboardingCopy.marketFigure)
                    .font(AppTheme.Typography.mono(size: 18, weight: .bold))
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.StageTag.highlight)
                Text(OnboardingCopy.marketDetail)
                    .font(AppTheme.Typography.feedMeta)
                    .foregroundStyle(AppTheme.WatchStage.ink)
            }
            Text(OnboardingCopy.marketSource)
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.WatchStage.ink.opacity(0.7))
        }
        .multilineTextAlignment(.center)
        .padding(.top, AppTheme.Space.xs)
        .accessibilityElement(children: .combine)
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
    let goal: CollectorGoal?
    var onContinue: () -> Void

    enum Example: String, CaseIterable, Identifiable {
        case buy = "Buy"
        case sell = "Sell"
        case deal = "Deal"

        var id: String { rawValue }

        /// The alert that matches what the collector came for.
        static func first(for goal: CollectorGoal?) -> Example {
            switch goal {
            case .sellRight, .trackValue: return .sell
            case .fairPrice: return .deal
            default: return .buy
            }
        }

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

        /// What the dashed line stands for.
        var lineLabel: String {
            switch self {
            case .buy, .sell: return "Your target \(CurrencyMath.formatUSD(cents: watch.estimatedMarketValueCents))"
            case .deal: return "New listing"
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
    @State private var example: Example
    @State private var drawn: CGFloat = 0
    @State private var hasLanded = false

    private var isStill: Bool { reduceMotion || LaunchConfiguration.isUITestMode }

    init(goal: CollectorGoal?, onContinue: @escaping () -> Void) {
        self.goal = goal
        self.onContinue = onContinue
        _example = State(initialValue: .first(for: goal))
    }

    var body: some View {
        OnboardingShowcasePage(
            title: OnboardingCopy.alertsTitle,
            subtitle: OnboardingCopy.alertsSubtitle,
            titleID: "alerts-title"
        ) {
            VStack(spacing: AppTheme.Space.xl) {
                picker
                notification
                    .opacity(hasLanded ? 1 : 0)
                    .offset(y: hasLanded || isStill ? 0 : -28)
                    .scaleEffect(hasLanded || isStill ? 1 : 0.95)
                chart
            }
            .padding(.horizontal, AppTheme.Space.lg)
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
                    Text(example.lineLabel)
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.WatchStage.ink.opacity(0.8))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        // The buy and deal lines fall to the target, so its empty side is below.
                        .offset(y: end.y + (example == .sell ? -26 : 8))
                    Circle()
                        .fill(AppTheme.WatchStage.ink)
                        .frame(width: 14, height: 14)
                        .scaleEffect(hasLanded || isStill ? 1 : 0.5)
                        .opacity(hasLanded ? 1 : 0)
                        .position(end)
                }
            }
        }
        .frame(minHeight: 200, maxHeight: .infinity)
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

/// Sample posts side by side. The next one peeks in, and the row nudges once to show that it moves.
struct CommunityView: View {
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var current: UUID?
    @State private var liked: Set<UUID> = []
    @State private var nudge: CGFloat = 0

    private let posts: [FeedPost]

    init(onContinue: @escaping () -> Void) {
        self.onContinue = onContinue
        posts = Array(FeedSeed.posts().prefix(4))
        _current = State(initialValue: posts.first?.id)
    }

    var body: some View {
        OnboardingShowcasePage(
            title: OnboardingCopy.communityTitle,
            subtitle: OnboardingCopy.communitySubtitle,
            titleID: "community-title"
        ) {
            VStack(spacing: AppTheme.Space.md) {
                ScrollView(.horizontal) {
                    HStack(spacing: AppTheme.Space.sm) {
                        ForEach(posts) { post in
                            card(post)
                                .containerRelativeFrame(.horizontal) { width, _ in width - 2 * AppTheme.Space.md }
                                .scrollTransition(.interactive) { content, phase in
                                    content
                                        .scaleEffect(phase.isIdentity ? 1 : 0.95)
                                        .opacity(phase.isIdentity ? 1 : 0.7)
                                }
                        }
                    }
                    .scrollTargetLayout()
                    .offset(x: nudge)
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $current)
                .contentMargins(.horizontal, AppTheme.Space.xl, for: .scrollContent)
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
                dots
            }
            .frame(maxHeight: .infinity)
        } footer: {
            PrimaryButton(title: "Continue", accessibilityID: "community-continue", action: onContinue)
        }
        .onChange(of: current) { Haptics.selection() }
        .task { await hint() }
    }

    private var dots: some View {
        HStack(spacing: 6) {
            ForEach(posts) { post in
                Capsule()
                    .fill(AppTheme.WatchStage.ink.opacity(post.id == current ? 1 : 0.35))
                    .frame(width: post.id == current ? 18 : 6, height: 6)
            }
        }
        .animation(AppTheme.Motion.snappy, value: current)
        .accessibilityHidden(true)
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
            if let watch = SampleWatchCatalog.all.first(where: { $0.displayName == post.watchName }) {
                CatalogWatchArtwork(sample: watch, size: 264)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, AppTheme.Space.md)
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

    /// Slides toward the next post and back, unless the collector already swiped.
    private func hint() async {
        guard !reduceMotion, !LaunchConfiguration.isUITestMode else { return }
        try? await Task.sleep(for: .milliseconds(900))
        for _ in 0..<2 {
            guard !Task.isCancelled, current == posts.first?.id else { return }
            withAnimation(.easeInOut(duration: 0.45)) { nudge = -56 }
            try? await Task.sleep(for: .milliseconds(480))
            withAnimation(AppTheme.Motion.reveal) { nudge = 0 }
            try? await Task.sleep(for: .milliseconds(1_600))
        }
    }
}

/// The stars fill one at a time, then the reviews land under them.
struct RatingsView: View {
    let ratings: AppRatings
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var filledStars = 0
    @State private var shownReviews = 0

    var body: some View {
        OnboardingShowcasePage(
            title: OnboardingCopy.ratingsTitle,
            subtitle: ratings.isSample ? OnboardingCopy.ratingsSampleSubtitle : OnboardingCopy.ratingsSubtitle,
            titleID: "ratings-title"
        ) {
            ViewThatFits(in: .vertical) {
                content
                ScrollView { content }
                    .scrollIndicators(.hidden)
            }
            .frame(maxHeight: .infinity)
        } footer: {
            PrimaryButton(title: "Continue", accessibilityID: "ratings-continue", action: onContinue)
        }
        .task { await play() }
    }

    private var content: some View {
        VStack(spacing: AppTheme.Space.xl) {
            score
            VStack(spacing: AppTheme.Space.sm) {
                ForEach(ratings.reviews) { review in
                    card(review, isShown: review.id < shownReviews)
                }
            }
        }
        .padding(.horizontal, AppTheme.Space.lg)
        .padding(.vertical, AppTheme.Space.md)
    }

    private var average: String { String(format: "%.1f", Double(ratings.averageTenths) / 10) }

    private var score: some View {
        VStack(spacing: AppTheme.Space.xs) {
            Text(average)
                .font(AppTheme.Typography.mono(size: 64, weight: .bold))
                .tracking(AppTheme.Tracking.numeric)
            HStack(spacing: AppTheme.Space.xs) {
                ForEach(0..<5, id: \.self) { index in
                    let isFilled = index < filledStars
                    star(fill: isFilled ? starFill(index) : 0)
                        .scaleEffect(isFilled || reduceMotion ? 1 : 0.9)
                }
            }
        }
        .foregroundStyle(AppTheme.WatchStage.ink)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(ratings.isSample ? "Sample rating, " : "")\(average) out of 5 stars")
    }

    /// How much of one star the average covers, from 0 to 1.
    private func starFill(_ index: Int) -> Double {
        min(max(Double(ratings.averageTenths) / 10 - Double(index), 0), 1)
    }

    private func star(fill: Double) -> some View {
        Image(systemName: "star.fill")
            .opacity(0.25)
            .overlay {
                Image(systemName: "star.fill")
                    .mask(alignment: .leading) {
                        Rectangle().scaleEffect(x: fill, anchor: .leading)
                    }
            }
            .font(.system(size: 28))
    }

    private func card(_ review: AppRatings.Review, isShown: Bool) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            HStack(spacing: 2) {
                ForEach(0..<5, id: \.self) { index in
                    Image(systemName: index < review.stars ? "star.fill" : "star")
                }
                Spacer(minLength: AppTheme.Space.sm)
                Text(review.author)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
            .font(.system(size: 13))
            Text(review.quote)
                .font(AppTheme.Typography.watchRowTitle)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(AppTheme.Color.textPrimary)
        .padding(AppTheme.Space.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.Color.surface, in: RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
        .offset(y: isShown || reduceMotion ? 0 : 16)
        .opacity(isShown ? 1 : 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(review.author), \(review.stars) out of 5 stars. \(review.quote)")
    }

    private func play() async {
        guard !reduceMotion, !LaunchConfiguration.isUITestMode else {
            filledStars = 5
            shownReviews = ratings.reviews.count
            return
        }
        try? await Task.sleep(for: .milliseconds(300))
        for count in 1...5 {
            if Task.isCancelled { return }
            Haptics.tick(0.3 + 0.1 * Double(count))
            withAnimation(AppTheme.Motion.snappy) { filledStars = count }
            try? await Task.sleep(for: .milliseconds(110))
        }
        for count in 1...max(ratings.reviews.count, 1) {
            if Task.isCancelled { return }
            withAnimation(AppTheme.Motion.reveal) { shownReviews = count }
            try? await Task.sleep(for: .milliseconds(80))
        }
    }
}
