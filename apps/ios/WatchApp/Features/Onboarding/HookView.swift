import SwiftUI

/// Welcome. Watches take turns, and each one brings its value, its gain, and a collector reacting to it.
struct HookView: View {
    let isSignedIn: Bool
    var onAppleSignIn: (AppleSignInPayload) -> Void
    var onStart: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var appleFailed = false
    @State private var tilt = 0.0

    private struct Scene {
        let watch: SampleWatchReference
        /// Sample value over the past year, as a percent of today's.
        let trend: [Int]
        let reaction: (emoji: String, name: String, text: String)

        var gainCents: Int { watch.estimatedMarketValueCents * (100 - trend[0]) / 10_000 * 100 }
    }

    private static let scenes = [
        Scene(watch: SampleWatchCatalog.rolexSubmariner, trend: [89, 90, 88, 92, 94, 93, 97, 100], reaction: ("❤️", "Maya", "liked this")),
        Scene(watch: SampleWatchCatalog.omegaSpeedmaster, trend: [93, 91, 92, 95, 94, 97, 98, 100], reaction: ("🚀", "Julian", "Moon ready")),
        Scene(watch: SampleWatchCatalog.cartierSantos, trend: [86, 88, 91, 90, 94, 95, 98, 100], reaction: ("😍", "Noah", "That bracelet")),
        Scene(watch: SampleWatchCatalog.tudorBlackBay58, trend: [94, 95, 93, 94, 97, 96, 98, 100], reaction: ("🔥", "Elena", "So good")),
        Scene(watch: SampleWatchCatalog.apRoyalOak, trend: [84, 87, 86, 91, 90, 95, 96, 100], reaction: ("🤯", "Julian", "Grail"))
    ]

    private var scene: Scene { Self.scenes[index] }
    private var watch: SampleWatchReference { scene.watch }
    private var gain: String { CurrencyMath.formatSignedUSD(cents: scene.gainCents) }
    private var price: String { CurrencyMath.formatUSD(cents: watch.estimatedMarketValueCents) }

    var body: some View {
        OnboardingStagePage {
            VStack(spacing: AppTheme.Space.md) {
                wordmark
                showcase.frame(maxHeight: .infinity)
            }
        } sheet: {
            OnboardingStageHeader(
                title: OnboardingCopy.hookTitle,
                subtitle: OnboardingCopy.hookSubtitle,
                titleID: "hook-title"
            )
            .padding(.vertical, AppTheme.Space.xs)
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
                .font(AppTheme.Typography.inter(size: 24, weight: .semibold, relativeTo: .title2))
                .tracking(AppTheme.Tracking.title)
                .foregroundStyle(AppTheme.WatchStage.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("TimeBox")
        .accessibilityIdentifier("hook-logo")
    }

    private var showcase: some View {
        // The stack keeps the tags in place while the watch inside it is replaced.
        ZStack {
            StageWatch(sample: watch)
                .id(watch.id)
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
        }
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
            .accessibilityLabel("\(watch.displayName), sample value \(price), sample one-year gain \(gain)")
    }

    /// Each tag keeps its spot. Only what it says changes with the watch.
    private var highlights: some View {
        ZStack {
            StageTagLabel(fill: AppTheme.StageTag.fill) {
                metric(price, OnboardingCopy.estimateLabel)
            }
            .staggeredEntrance(2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            StageTagLabel(fill: AppTheme.StageTag.fill) {
                VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                    DrawnTrend(values: scene.trend)
                        .frame(width: 76, height: 24)
                        .id(watch.id)
                        .transition(.opacity)
                    metric(gain, OnboardingCopy.gainLabel, valueColor: AppTheme.Color.positive)
                }
            }
            // The white tag needs the dark green in both appearances.
            .environment(\.colorScheme, .light)
            .staggeredEntrance(7)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)

            StageTagLabel(fill: AppTheme.StageTag.fill) {
                HStack(spacing: AppTheme.Space.xs) {
                    Text(scene.reaction.emoji).font(.system(size: 24))
                    VStack(alignment: .leading, spacing: 0) {
                        Text(scene.reaction.name).font(AppTheme.Typography.watchRowTitle)
                        Text(scene.reaction.text).font(AppTheme.Typography.caption).opacity(0.7)
                    }
                }
                .id(watch.id)
                .transition(.opacity)
            }
            .staggeredEntrance(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.xs)
    }

    private func metric(_ value: String, _ label: String, valueColor: Color = AppTheme.StageTag.ink) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(AppTheme.Typography.mono(size: 17, weight: .bold))
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(valueColor)
                .contentTransition(.numericText())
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

/// The gain line draws itself from left to right each time a watch arrives.
private struct DrawnTrend: View {
    let values: [Int]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDrawn = false

    var body: some View {
        ValueTrend(values: values, lineWidth: 2.5, progress: isDrawn || reduceMotion ? 1 : 0)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.2).delay(0.35)) { isDrawn = true }
            }
    }
}
