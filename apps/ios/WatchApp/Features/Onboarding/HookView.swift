import SwiftUI

/// Welcome. Watches take turns, and each one brings its value and different collectors reacting to it.
struct HookView: View {
    let isSignedIn: Bool
    var onAppleSignIn: (String?) -> Void
    var onStart: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var appleFailed = false
    @State private var tilt = 0.0

    private enum Tag {
        case price
        case box
        case reaction(emoji: String, name: String, text: String)
    }

    private struct Scene {
        let watch: SampleWatchReference
        /// Every scene puts its tags in different places.
        let tags: [(place: Alignment, tag: Tag)]
        let emoji: [String]
    }

    private static let scenes = [
        Scene(watch: SampleWatchCatalog.rolexSubmariner, tags: [
            (.topLeading, .price), (.trailing, .box),
            (.bottomLeading, .reaction(emoji: "❤️", name: "Maya", text: "liked this"))
        ], emoji: ["❤️", "😍", "❤️"]),
        Scene(watch: SampleWatchCatalog.omegaSpeedmaster, tags: [
            (.topTrailing, .reaction(emoji: "🚀", name: "Julian", text: "Moon ready")), (.leading, .box),
            (.bottomTrailing, .price)
        ], emoji: ["🚀", "🔥", "🌕"]),
        Scene(watch: SampleWatchCatalog.cartierSantos, tags: [
            (.topLeading, .reaction(emoji: "😍", name: "Noah", text: "That bracelet")), (.bottomLeading, .price),
            (.bottomTrailing, .reaction(emoji: "👏", name: "Elena", text: "Great pick"))
        ], emoji: ["😍", "👏", "✨"]),
        Scene(watch: SampleWatchCatalog.tudorBlackBay58, tags: [
            (.topTrailing, .price), (.leading, .reaction(emoji: "🔥", name: "Elena", text: "So good")),
            (.bottomTrailing, .box)
        ], emoji: ["🔥", "🌊", "🔥"]),
        Scene(watch: SampleWatchCatalog.apRoyalOak, tags: [
            (.topLeading, .box), (.trailing, .price),
            (.bottomLeading, .reaction(emoji: "🤯", name: "Julian", text: "Grail"))
        ], emoji: ["🤯", "👑", "💎"])
    ]

    private var scene: Scene { Self.scenes[index] }
    private var watch: SampleWatchReference { scene.watch }
    private var price: String { CurrencyMath.formatUSD(cents: watch.estimatedMarketValueCents) }

    var body: some View {
        OnboardingStagePage(sheetPadding: AppTheme.Space.xl) {
            VStack(spacing: AppTheme.Space.md) {
                wordmark
                showcase.frame(maxHeight: .infinity)
            }
        } sheet: {
            OnboardingSheetHeader(
                title: OnboardingCopy.hookTitle,
                subtitle: OnboardingCopy.hookSubtitle,
                titleID: "hook-title"
            )
        } footer: {
            if isSignedIn {
                PrimaryButton(title: OnboardingCopy.hookAction, accessibilityID: "hook-get-started", action: onStart)
            } else {
                if appleFailed {
                    Text(OnboardingCopy.appleFailed)
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.Color.negative)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, AppTheme.Space.xs)
                        .accessibilityIdentifier("hook-apple-error")
                }
                AppleSignInButton(onSignIn: onAppleSignIn, onFailure: { appleFailed = true })
            }
        }
        .task { await cycle() }
    }

    private var wordmark: some View {
        HStack(spacing: AppTheme.Space.xs) {
            Image("LaunchLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 36, height: 36)
            Text("TimeBox")
                .font(AppTheme.Typography.inter(size: 24, weight: .bold, relativeTo: .title2))
                .tracking(AppTheme.Tracking.title)
                .foregroundStyle(AppTheme.WatchStage.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("TimeBox")
        .accessibilityIdentifier("hook-logo")
    }

    private var showcase: some View {
        StageWatch(sample: watch)
            .id(watch.id)
            .transition(.opacity.combined(with: .scale(scale: 0.96)))
            .rotation3DEffect(.degrees(tilt), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .overlay { highlights }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { if !reduceMotion { tilt = max(-32, min(32, $0.translation.width / 4)) } }
                    .onEnded { value in
                        if abs(value.translation.width) > 60 { advance() }
                        withAnimation(AppTheme.Motion.press) { tilt = 0 }
                    }
            )
            .onTapGesture(perform: advance)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(watch.displayName), sample value \(price)")
    }

    private var highlights: some View {
        ZStack {
            ForEach(Array(scene.tags.enumerated()), id: \.offset) { order, item in
                tag(item.tag)
                    .staggeredEntrance(2 + order * 5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: item.place)
            }
            if !reduceMotion, !LaunchConfiguration.isUITestMode {
                ForEach(Array(scene.emoji.enumerated()), id: \.offset) { order, emoji in
                    FloatingEmoji(emoji: emoji, order: order)
                }
            }
        }
        .id(watch.id)
        .transition(.opacity)
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.xs)
    }

    @ViewBuilder
    private func tag(_ tag: Tag) -> some View {
        switch tag {
        case .price:
            StageTagLabel(fill: AppTheme.StageTag.fill) {
                metric(price, OnboardingCopy.estimateLabel)
            }
        case .box:
            StageTagLabel(fill: AppTheme.StageTag.highlight) {
                metric("\(index + 1) of \(Self.scenes.count)", "In your box")
            }
        case let .reaction(emoji, name, text):
            StageTagLabel(fill: AppTheme.StageTag.fill) {
                HStack(spacing: AppTheme.Space.xs) {
                    Text(emoji).font(.system(size: 24))
                    VStack(alignment: .leading, spacing: 0) {
                        Text(name).font(AppTheme.Typography.watchRowTitle)
                        Text(text).font(AppTheme.Typography.caption).opacity(0.7)
                    }
                }
            }
        }
    }

    private func metric(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(AppTheme.Typography.mono(size: 17, weight: .bold))
                .tracking(AppTheme.Tracking.numeric)
            Text(label).font(AppTheme.Typography.caption).opacity(0.7)
        }
    }

    private func advance() {
        Haptics.selection()
        next()
    }

    private func next() {
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion)) {
            index = (index + 1) % Self.scenes.count
        }
    }

    private func cycle() async {
        guard !reduceMotion, !LaunchConfiguration.isUITestMode else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            if tilt == 0 { next() }
        }
    }
}

/// A solid tag that floats over the stage.
private struct StageTagLabel<Content: View>: View {
    let fill: Color
    @ViewBuilder var content: Content

    var body: some View {
        content
            .foregroundStyle(AppTheme.StageTag.ink)
            .padding(.horizontal, AppTheme.Space.sm)
            .padding(.vertical, AppTheme.Space.xs)
            .background(fill, in: RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
            .shadow(color: .black.opacity(0.35), radius: 12, y: 8)
            .fixedSize()
    }
}

/// Rises past the watch and fades, like a live reaction.
private struct FloatingEmoji: View {
    let emoji: String
    let order: Int
    @State private var hasRisen = false

    var body: some View {
        Text(emoji)
            .font(.system(size: [30, 22, 26][order % 3]))
            .rotationEffect(.degrees(hasRisen ? [14, -18, 10][order % 3] : 0))
            .offset(x: [-96, 104, 78][order % 3], y: hasRisen ? -120 : 90)
            .opacity(hasRisen ? 0 : 1)
            .scaleEffect(hasRisen ? 1.1 : 0.6)
            .onAppear {
                withAnimation(.easeOut(duration: 2).delay(0.5 + Double(order) * 0.3)) { hasRisen = true }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
