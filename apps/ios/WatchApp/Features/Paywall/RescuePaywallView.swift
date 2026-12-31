import SwiftUI

/// A gift drops onto the dark stage. Opening it throws confetti and shows the first-year discount.
struct RescuePaywallView: View {
    @Binding var legalDocument: PaywallLegalDocument?
    var onClaim: () -> Void
    var onClose: () -> Void
    var onRestore: () -> Void
    var isClaiming: Bool = false
    var claimError: String? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasLanded = false
    @State private var isOpen = false
    @State private var showsOffer = false
    @State private var shake: CGFloat = 0
    @State private var openedAt: Date?
    /// The lid drops back on, so the offer shows a whole gift.
    @State private var isRewrapped = false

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
                    .font(AppTheme.Typography.paywallHeadline)
                    .tracking(AppTheme.Tracking.paywallHeadline)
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
        ScrollView {
            VStack(spacing: AppTheme.Space.lg) {
                VStack(spacing: 0) {
                    GiftBox(isOpen: !isRewrapped)
                        .frame(width: 196, height: 196)
                        .accessibilityHidden(true)
                    Text("\(PricingCatalog.rescueDiscountPercent)% off")
                        .font(AppTheme.Typography.paywallDisplay)
                        .tracking(AppTheme.Tracking.paywallDisplay)
                        .foregroundStyle(AppTheme.Gift.gold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .accessibilityIdentifier("rescue-save-badge")
                    Text("your first year of TimeBox")
                        .font(AppTheme.Typography.title3)
                        .foregroundStyle(AppTheme.WatchStage.ink)
                }
                voucher.staggeredEntrance(4)
            }
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.top, AppTheme.Space.xl)
            .padding(.bottom, AppTheme.Space.md)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) { offerFooter }
        .transition(reduceMotion ? .opacity : .scale(scale: 0.9, anchor: UnitPoint(x: 0.5, y: 0.35)).combined(with: .opacity))
        .task { await rewrap() }
    }

    private var offerFooter: some View {
        VStack(spacing: AppTheme.Space.xs) {
            Button {
                guard !isClaiming else { return }
                Haptics.heavyImpact()
                onClaim()
            } label: {
                ZStack {
                    Text("Claim \(PricingCatalog.rescueDiscountPercent)% off")
                        .font(AppTheme.Typography.headline)
                        .foregroundStyle(AppTheme.StageTag.ink)
                        .opacity(isClaiming ? 0 : 1)
                    if isClaiming {
                        ProgressView()
                            .tint(AppTheme.StageTag.ink)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(AppTheme.Gift.gold, in: Capsule())
            }
            .buttonStyle(TactileButtonStyle())
            .disabled(isClaiming)
            .accessibilityIdentifier("rescue-claim")
            .accessibilityValue(isClaiming ? "Loading" : "")
            Text(claimError ?? PaywallCopy.rescueDisclosure(pricing: pricing, trialDays: EntitlementState.trialLengthDays))
                .font(AppTheme.Typography.paywallFooter)
                .foregroundStyle(AppTheme.WatchStage.ink.opacity(0.75))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(claimError == nil ? "rescue-billing-disclosure" : "rescue-purchase-error")
            PaywallFooterLinks(legalDocument: $legalDocument, onRestore: onRestore)
        }
        .padding(.horizontal, AppTheme.Space.lg)
        .padding(.top, AppTheme.Space.sm)
        .background(AppTheme.WatchStage.edge.ignoresSafeArea(edges: .bottom))
        .environment(\.colorScheme, .dark)
    }

    /// Two-part ticket: the price on top, what it works out to below the perforation.
    private var voucher: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                Text("A welcome gift for your collection")
                    .font(AppTheme.Typography.watchRowTitle)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("rescue-title")
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.sm) { amounts }
                    VStack(alignment: .leading, spacing: AppTheme.Space.xxs) { amounts }
                }
                Text(PaywallCopy.valueLine)
                    .font(AppTheme.Typography.feedMeta)
                    .opacity(0.7)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(AppTheme.Space.md)
            HStack(spacing: AppTheme.Space.md) {
                stub("Works out to", pricing.rescue.monthlyDisplay)
                    .accessibilityIdentifier("rescue-annual-monthly")
                stub("You save", CurrencyMath.formatUSD(cents: pricing.rescueSavingsCents))
            }
            .padding(AppTheme.Space.md)
            .overlay(alignment: .top) {
                Line()
                    .stroke(AppTheme.StageTag.ink.opacity(0.3), style: StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
                    .frame(height: 1.5)
                    .padding(.horizontal, AppTheme.Space.lg)
            }
            .background {
                HStack {
                    Circle().frame(width: 22, height: 22).offset(x: -11)
                    Spacer()
                    Circle().frame(width: 22, height: 22).offset(x: 11)
                }
                .foregroundStyle(AppTheme.WatchStage.mid)
                .frame(maxHeight: .infinity, alignment: .top)
                .offset(y: -11)
            }
        }
        .foregroundStyle(AppTheme.StageTag.ink)
        .background(AppTheme.Gift.paper)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
        .shadow(color: .black.opacity(0.35), radius: 20, y: 12)
    }

    private func stub(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(AppTheme.Typography.caption).opacity(0.7)
            Text(value)
                .font(AppTheme.Typography.mono(size: 18, weight: .bold))
                .tracking(AppTheme.Tracking.numeric)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var amounts: some View {
        Text(pricing.rescue.annualDisplay)
            .font(AppTheme.Typography.mono(size: 32, weight: .bold))
            .tracking(AppTheme.Tracking.hero)
            .fixedSize()
            .accessibilityIdentifier("rescue-annual")
        Text(pricing.list.annualDisplay)
            .font(AppTheme.Typography.mono(size: 14, weight: .medium))
            .tracking(AppTheme.Tracking.numeric)
            .strikethrough()
            .opacity(0.6)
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

    private func rewrap() async {
        try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 450))
        if Task.isCancelled { return }
        withAnimation(reduceMotion ? AppTheme.Motion.quick : .spring(response: 0.5, dampingFraction: 0.68)) { isRewrapped = true }
        try? await Task.sleep(for: .milliseconds(220))
        if !Task.isCancelled { Haptics.mediumImpact() }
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

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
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
