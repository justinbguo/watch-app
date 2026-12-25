import SwiftUI

/// A gift drops onto the dark stage. Opening it throws confetti and shows the first-year discount.
struct RescuePaywallView: View {
    @Binding var legalDocument: PaywallLegalDocument?
    var onClaim: () -> Void
    var onClose: () -> Void
    var onRestore: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasLanded = false
    @State private var isOpen = false
    @State private var showsOffer = false
    @State private var shake: CGFloat = 0
    @State private var openedAt: Date?

    private let pricing = PricingCatalog.annual

    var body: some View {
        Group {
            if showsOffer {
                offer
            } else {
                wrapped
            }
        }
        .background {
            ZStack {
                WatchDetailStage()
                RadialGradient(
                    colors: [AppTheme.Gift.gold.opacity(isOpen ? 0.3 : 0.14), .clear],
                    center: UnitPoint(x: 0.5, y: showsOffer ? 0.26 : 0.42),
                    startRadius: 0,
                    endRadius: isOpen ? 360 : 240
                )
            }
            .ignoresSafeArea()
        }
        .overlay {
            if let openedAt, !reduceMotion {
                ConfettiBurst(start: openedAt)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .topTrailing) {
            CloseIconButton(accessibilityID: "rescue-close", action: onClose)
                .environment(\.colorScheme, .dark)
                .padding(.trailing, AppTheme.Space.md)
        }
        .task { await land() }
    }

    // MARK: Wrapped

    private var wrapped: some View {
        VStack(spacing: AppTheme.Space.xl) {
            Spacer(minLength: 0)
            Button(action: open) {
                GiftBox(isOpen: isOpen)
                    .frame(width: 270, height: 270)
                    .modifier(Shake(progress: shake))
                    .scaleEffect(isOpen ? 1.12 : 1, anchor: .bottom)
            }
            .buttonStyle(TactileButtonStyle())
            .offset(y: hasLanded || reduceMotion ? 0 : -700)
            .accessibilityLabel("Gift")
            .accessibilityIdentifier("rescue-gift")
            VStack(spacing: AppTheme.Space.xs) {
                Text("Before you go")
                    .font(AppTheme.Typography.stepTitle)
                    .tracking(AppTheme.Tracking.stepTitle)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("rescue-wrapped-title")
                Text("We have something for you.")
                    .font(AppTheme.Typography.body)
                    .opacity(0.75)
            }
            .foregroundStyle(AppTheme.WatchStage.ink)
            .multilineTextAlignment(.center)
            .opacity(hasLanded && !isOpen ? 1 : 0)
            Spacer(minLength: 0)
            Button(action: open) {
                Text("Open it")
                    .font(AppTheme.Typography.headline)
                    .foregroundStyle(AppTheme.WatchStage.edge)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(AppTheme.WatchStage.ink, in: Capsule())
            }
            .buttonStyle(TactileButtonStyle())
            .opacity(hasLanded && !isOpen ? 1 : 0)
            .accessibilityIdentifier("rescue-open")
        }
        .padding(.horizontal, AppTheme.Space.lg)
        .padding(.bottom, AppTheme.Space.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .transition(.opacity)
    }

    // MARK: Offer

    private var offer: some View {
        OnboardingStagePage {
            VStack(spacing: 0) {
                GiftBox(isOpen: true)
                    .frame(width: 168, height: 168)
                    .padding(.top, AppTheme.Space.sm)
                    .accessibilityHidden(true)
                Text("\(PricingCatalog.rescueDiscountPercent)% off")
                    .font(AppTheme.Typography.inter(size: 76, weight: .bold, relativeTo: .largeTitle))
                    .tracking(-4)
                    .foregroundStyle(AppTheme.Gift.gold)
                    .shadow(color: AppTheme.Gift.gold.opacity(0.45), radius: 24)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .accessibilityIdentifier("rescue-save-badge")
                Text("your first year")
                    .font(AppTheme.Typography.title3)
                    .foregroundStyle(AppTheme.WatchStage.ink)
            }
            .padding(.horizontal, AppTheme.Space.lg)
        } sheet: {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                OnboardingSheetHeader(
                    title: "A welcome gift for your collection",
                    subtitle: PaywallCopy.valueLine,
                    titleID: "rescue-title"
                )
                price
            }
        } footer: {
            PrimaryButton(title: "Claim \(PricingCatalog.rescueDiscountPercent)% off", accessibilityID: "rescue-claim", action: onClaim)
            Text(PaywallCopy.rescueDisclosure(pricing: pricing, trialDays: EntitlementState.trialLengthDays))
                .font(AppTheme.Typography.paywallFooter)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, AppTheme.Space.xs)
                .accessibilityIdentifier("rescue-billing-disclosure")
            PaywallFooterLinks(legalDocument: $legalDocument, onRestore: onRestore)
        }
        .transition(reduceMotion ? .opacity : .scale(scale: 0.7, anchor: UnitPoint(x: 0.5, y: 0.35)).combined(with: .opacity))
    }

    private var price: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.sm) { amounts }
                VStack(alignment: .leading, spacing: AppTheme.Space.xxs) { amounts }
            }
            Text("\(pricing.rescue.monthlyDisplay). You save \(CurrencyMath.formatUSD(cents: pricing.rescueSavingsCents)).")
                .font(AppTheme.Typography.mono(size: 14, weight: .medium))
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("rescue-annual-monthly")
        }
        .padding(AppTheme.Space.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.Color.accentMuted, in: RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
    }

    @ViewBuilder
    private var amounts: some View {
        Text(pricing.rescue.annualDisplay)
            .font(AppTheme.Typography.mono(size: 28, weight: .bold))
            .tracking(AppTheme.Tracking.hero)
            .foregroundStyle(AppTheme.Color.textPrimary)
            .fixedSize()
            .accessibilityIdentifier("rescue-annual")
        Text(pricing.list.annualDisplay)
            .font(AppTheme.Typography.mono(size: 15, weight: .medium))
            .tracking(AppTheme.Tracking.numeric)
            .foregroundStyle(AppTheme.Color.textSecondary)
            .strikethrough()
            .fixedSize()
            .accessibilityLabel("Was \(pricing.list.annualDisplay)")
    }

    // MARK: Motion

    /// Waits for the paywall to clear, drops the gift, then rattles it until it opens.
    private func land() async {
        guard !hasLanded else { return }
        try? await Task.sleep(for: .milliseconds(reduceMotion ? 200 : 520))
        if Task.isCancelled { return }
        withAnimation(reduceMotion ? AppTheme.Motion.quick : .spring(response: 0.5, dampingFraction: 0.62)) { hasLanded = true }
        try? await Task.sleep(for: .milliseconds(260))
        if Task.isCancelled { return }
        Haptics.heavyImpact()
        while !reduceMotion, !isOpen {
            try? await Task.sleep(for: .milliseconds(1_100))
            if Task.isCancelled || isOpen { return }
            Haptics.tick(0.7)
            withAnimation(.linear(duration: 0.5)) { shake += 1 }
        }
    }

    private func open() {
        guard hasLanded, !isOpen else { return }
        Haptics.heavyImpact()
        openedAt = Date()
        withAnimation(reduceMotion ? AppTheme.Motion.quick : .spring(response: 0.6, dampingFraction: 0.7)) { isOpen = true }
        Task {
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 150 : 620))
            Haptics.success()
            withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion)) { showsOffer = true }
        }
    }
}

/// The box with a lid that flies off.
private struct GiftBox: View {
    let isOpen: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Image("rescue-gift-base")
                    .resizable()
                    .scaledToFit()
                    .shadow(color: .black.opacity(0.5), radius: 24, y: 18)
                Image("rescue-gift-lid")
                    .resizable()
                    .scaledToFit()
                    .rotationEffect(.degrees(isOpen && !reduceMotion ? 38 : 0))
                    .offset(
                        x: isOpen && !reduceMotion ? proxy.size.width * 0.7 : 0,
                        y: isOpen && !reduceMotion ? -proxy.size.height * 1.5 : 0
                    )
                    .opacity(isOpen ? 0 : 1)
            }
        }
    }
}

/// Three quick side-to-side tilts per unit of progress.
private struct Shake: GeometryEffect {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let phase = progress - progress.rounded(.down)
        let angle = sin(phase * .pi * 6) * (1 - phase) * 0.09
        let pivot = CGPoint(x: size.width / 2, y: size.height)
        return ProjectionTransform(
            CGAffineTransform(translationX: pivot.x, y: pivot.y)
                .rotated(by: angle)
                .translatedBy(x: -pivot.x, y: -pivot.y)
        )
    }
}

/// One burst from the middle of the screen. Every piece follows a fixed path, so nothing is stored per frame.
private struct ConfettiBurst: View {
    let start: Date

    private struct Piece {
        var velocity: CGVector
        var spin: Double
        var size: CGSize
        var color: Color
        var isRound: Bool
    }

    private static let duration: TimeInterval = 4
    private static let pieces: [Piece] = {
        var generator = SystemRandomNumberGenerator()
        let colors = [
            AppTheme.Gift.gold, AppTheme.Gift.gold, AppTheme.WatchStage.ink,
            SwiftUI.Color(red: 0.24, green: 0.80, blue: 0.54), SwiftUI.Color(red: 0.62, green: 0.90, blue: 0.76)
        ]
        return (0..<130).map { index in
            let angle = Double.random(in: -2.75 ... -0.39, using: &generator)
            let speed = Double.random(in: 480...1_250, using: &generator)
            return Piece(
                velocity: CGVector(dx: cos(angle) * speed * 0.62, dy: sin(angle) * speed),
                spin: Double.random(in: -9...9, using: &generator),
                size: CGSize(width: .random(in: 6...10, using: &generator), height: .random(in: 9...16, using: &generator)),
                color: colors[index % colors.count],
                isRound: index % 6 == 0
            )
        }
    }()

    @State private var isDone = false

    var body: some View {
        TimelineView(.animation(paused: isDone)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSince(start)
                guard time >= 0, time < Self.duration else { return }
                // Air slows the pieces, then they fall at a steady speed.
                let drag = (1 - exp(-1.9 * time)) / 1.9
                context.opacity = min(1, (Self.duration - time) / 0.9)
                for piece in Self.pieces {
                    var layer = context
                    layer.translateBy(
                        x: size.width / 2 + piece.velocity.dx * drag,
                        y: size.height * 0.42 + piece.velocity.dy * drag + 300 * (time - drag)
                    )
                    layer.rotate(by: .radians(piece.spin * time))
                    // Squashing one side reads as paper turning over.
                    layer.scaleBy(x: 1, y: max(0.15, abs(cos(piece.spin * time * 0.9))))
                    let rect = CGRect(x: -piece.size.width / 2, y: -piece.size.height / 2, width: piece.size.width, height: piece.size.height)
                    layer.fill(
                        piece.isRound
                            ? Path(ellipseIn: CGRect(x: -4, y: -4, width: 8, height: 8))
                            : Path(roundedRect: rect, cornerRadius: 1.5),
                        with: .color(piece.color)
                    )
                }
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(Self.duration))
            isDone = true
        }
    }
}
