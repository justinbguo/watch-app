import SwiftUI

/// Welcome. One watch with its value, its place in the box, and a like from a collector.
struct HookView: View {
    let isSignedIn: Bool
    var onAppleSignIn: (String?) -> Void
    var onStart: () -> Void
    var onExploreDemo: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var appleFailed = false
    @State private var tilt = 0.0

    private static let watches = [
        SampleWatchCatalog.rolexSubmariner,
        SampleWatchCatalog.omegaSpeedmaster,
        SampleWatchCatalog.cartierSantos,
        SampleWatchCatalog.tudorBlackBay58,
        SampleWatchCatalog.apRoyalOak
    ]

    private var watch: SampleWatchReference { Self.watches[index] }
    private var price: String { CurrencyMath.formatUSD(cents: watch.estimatedMarketValueCents) }

    var body: some View {
        OnboardingStagePage {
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
        } sheet: {
            OnboardingSheetHeader(
                title: OnboardingCopy.hookTitle,
                subtitle: OnboardingCopy.hookSubtitle,
                titleID: "hook-title",
                titleFont: AppTheme.Typography.display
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
                    .padding(.bottom, AppTheme.Space.xs)
                SecondaryButton(title: OnboardingCopy.hookNoAccount, accessibilityID: "hook-get-started", action: onStart)
            }
            TextLinkButton(title: OnboardingCopy.hookDemo, accessibilityID: "hook-explore-demo", action: onExploreDemo)
        }
        .task { await cycle() }
    }

    /// Value, collection, and collectors: the three things the app does, around one watch.
    private var highlights: some View {
        ZStack {
            highlight(alignment: .topLeading, order: 0) {
                Text(price)
                    .font(AppTheme.Typography.mono(size: 17, weight: .bold))
                    .tracking(AppTheme.Tracking.numeric)
                    .contentTransition(.numericText(value: Double(watch.estimatedMarketValueCents)))
                Text(OnboardingCopy.estimateLabel).font(AppTheme.Typography.caption).opacity(0.75)
            }
            highlight(alignment: .trailing, order: 1) {
                Text("\(index + 1) of \(Self.watches.count)")
                    .font(AppTheme.Typography.mono(size: 17, weight: .bold))
                    .tracking(AppTheme.Tracking.numeric)
                Text("In your box").font(AppTheme.Typography.caption).opacity(0.75)
            }
            highlight(alignment: .bottomLeading, order: 2) {
                HStack(spacing: AppTheme.Space.xs) {
                    Image(systemName: "heart.fill").font(.system(size: 15))
                    Text("Maya liked this").font(AppTheme.Typography.watchRowTitle)
                }
            }
        }
        .foregroundStyle(AppTheme.WatchStage.ink)
        .padding(.horizontal, AppTheme.Space.md)
    }

    private func highlight<Content: View>(
        alignment: Alignment,
        order: Int,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 0, content: content)
            .padding(.horizontal, AppTheme.Space.sm)
            .padding(.vertical, AppTheme.Space.xs)
            .background(AppTheme.WatchStage.mid, in: RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
            .shadow(color: .black.opacity(0.35), radius: 12, y: 8)
            .staggeredEntrance(order * 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }

    private func advance() {
        Haptics.selection()
        next()
    }

    private func next() {
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion)) {
            index = (index + 1) % Self.watches.count
        }
    }

    private func cycle() async {
        guard !reduceMotion, !LaunchConfiguration.isUITestMode else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled else { return }
            if tilt == 0 { next() }
        }
    }
}
