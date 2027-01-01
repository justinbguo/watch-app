import SwiftUI
import UIKit

/// The onboarding sample: the watch as large as the screen allows, and what it is worth under it.
struct WatchScanResultView: View {
    let result: WatchScanResultModel
    /// Onboarding labels the value as a sample.
    var isSample = false
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var labelCount = 0
    @State private var isShown = false

    /// Labels need a cutout to point at and room to sit.
    private var showsLabels: Bool { artworkSample != nil && !typeSize.isAccessibilitySize }

    private var artworkSample: SampleWatchReference? {
        result.sample.flatMap { WatchCatalog.bundledArtworkID(for: $0) == nil ? nil : $0 }
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: AppTheme.Space.lg) {
                    stage.frame(minHeight: AppTheme.Layout.scanResultStageMinimum, maxHeight: .infinity)
                    details
                }
                .padding(.bottom, AppTheme.Space.md)
                .frame(minHeight: proxy.size.height)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter(background: AppTheme.ScanPage.ground, bottomPadding: AppTheme.Space.lg) {
                PrimaryButton(title: "Continue", accessibilityID: "scan-result-continue", action: onContinue)
            }
            .environment(\.primaryButtonKind, .white)
        }
        .background { WatchDetailStage().ignoresSafeArea() }
        .task { await reveal() }
    }

    // MARK: Stage

    private var stage: some View {
        GeometryReader { proxy in
            ZStack {
                // The cutout sits in a square that can be wider than the screen.
                Color.clear
                    .overlay { watch(height: proxy.size.height) }
                    .scaleEffect(isShown || reduceMotion ? 1 : 0.9)
                    .opacity(isShown ? 1 : 0)
                if showsLabels { labels(in: proxy.size, watchHeight: proxy.size.height) }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(result.displayName)
        .accessibilityValue(result.facts)
        .accessibilityIdentifier("scan-result-watch")
    }

    @ViewBuilder
    private func watch(height: CGFloat) -> some View {
        if let artworkSample {
            CatalogWatchArtwork(sample: artworkSample, size: height)
                .shadow(color: .black.opacity(0.45), radius: 20, y: 14)
        } else {
            WatchArtworkView(brand: result.brand, reference: result.referenceNumber, size: height, presentation: .plain)
        }
    }

    // MARK: Labels

    private struct WatchLabel: Identifiable {
        let id: WatchScanAttributeKind
        let title: String
        let value: String
        /// Point on the watch, as a share of the cutout from its center.
        let anchor: CGPoint
        let isLeading: Bool
        /// Height of the label, as a share of the stage.
        let y: CGFloat
    }

    private var watchLabels: [WatchLabel] {
        [
            label(.dialMaterial, "Dial", CGPoint(x: -0.16, y: -0.05), isLeading: true, y: 0.16),
            label(.reference, "Reference", CGPoint(x: 0.16, y: -0.2), isLeading: false, y: 0.24),
            label(.caseSize, "Case", CGPoint(x: 0.34, y: 0.07), isLeading: false, y: 0.8),
            label(.movement, "Movement", CGPoint(x: -0.12, y: 0.08), isLeading: true, y: 0.87),
            label(.bezel, "Bezel", CGPoint(x: 0.2, y: -0.17), isLeading: false, y: 0.24),
            label(.strap, "Strap", CGPoint(x: -0.08, y: 0.34), isLeading: true, y: 0.87)
        ].compactMap { $0 }
    }

    private func label(
        _ kind: WatchScanAttributeKind, _ title: String, _ anchor: CGPoint, isLeading: Bool, y: CGFloat
    ) -> WatchLabel? {
        guard let raw = result.attributes.first(where: { $0.kind == kind })?.value else { return nil }
        // "Black / Oystersteel" describes the dial, then the case.
        let value = kind == .dialMaterial ? raw.components(separatedBy: " / ")[0] : raw
        guard !value.isEmpty, value != "—" else { return nil }
        return WatchLabel(id: kind, title: title, value: value, anchor: anchor, isLeading: isLeading, y: y)
    }

    private func labels(in size: CGSize, watchHeight: CGFloat) -> some View {
        let watchWidth = watchHeight * cutoutAspect
        return ZStack {
            ForEach(Array(watchLabels.enumerated()), id: \.element.id) { index, label in
                let isShown = index < labelCount
                let start = CGPoint(
                    x: size.width / 2 + label.anchor.x * watchWidth,
                    y: size.height / 2 + label.anchor.y * watchHeight
                )
                let end = CGPoint(x: label.isLeading ? 56 : size.width - 56, y: label.y * size.height)
                Path { path in
                    path.move(to: start)
                    path.addLine(to: end)
                }
                .trim(from: 0, to: isShown ? 1 : 0)
                .stroke(AppTheme.StageTag.fill.opacity(0.85), lineWidth: 1.5)
                Circle()
                    .fill(AppTheme.StageTag.fill)
                    .frame(width: 9, height: 9)
                    .shadow(color: .black.opacity(0.5), radius: 3)
                    .scaleEffect(isShown || reduceMotion ? 1 : 0.95)
                    .opacity(isShown ? 1 : 0)
                    .position(start)
                VStack(alignment: .leading, spacing: 1) {
                    Text(label.value).font(AppTheme.Typography.watchRowTitle)
                    Text(label.title).font(AppTheme.Typography.caption).opacity(0.7)
                }
                .lineLimit(1)
                .foregroundStyle(AppTheme.StageTag.ink)
                .padding(.horizontal, AppTheme.Space.sm)
                .padding(.vertical, AppTheme.Space.xs)
                .background(AppTheme.StageTag.fill, in: RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
                .shadow(color: .black.opacity(0.35), radius: 12, y: 8)
                .fixedSize()
                .scaleEffect(isShown || reduceMotion ? 1 : 0.6)
                .opacity(isShown ? 1 : 0)
                .frame(width: size.width - AppTheme.Space.md * 2, alignment: label.isLeading ? .leading : .trailing)
                .position(x: size.width / 2, y: end.y)
            }
        }
    }

    private var cutoutAspect: CGFloat {
        guard let id = artworkSample.flatMap({ WatchCatalog.bundledArtworkID(for: $0) }),
              let image = UIImage(named: "watch-\(id)"), image.size.height > 0 else { return 0.55 }
        return image.size.width / image.size.height
    }

    // MARK: Details

    private var details: some View {
        VStack(spacing: AppTheme.Space.md) {
            VStack(spacing: AppTheme.Space.xxs) {
                Text(result.displayName)
                    .font(AppTheme.Typography.title3)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.ScanPage.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("scan-result-name")
                // The labels already say this on a watch with a cutout.
                if !showsLabels, !result.facts.isEmpty { ScanCaption(result.facts) }
            }
            ScanPriceDetails(result: result, isSample: isSample)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, AppTheme.Space.lg)
    }

    // MARK: Motion

    private func reveal() async {
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion)) { isShown = true }
        guard showsLabels else { return }
        let beat = LaunchConfiguration.scanRevealBeatNanoseconds
        for index in watchLabels.indices {
            try? await Task.sleep(nanoseconds: beat)
            if Task.isCancelled { return }
            Haptics.lightImpact()
            withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.press, reduceMotion: reduceMotion)) { labelCount = index + 1 }
        }
    }
}

/// What a watch is worth and where that comes from, with every way to correct it.
struct ScanPriceDetails: View {
    let result: WatchScanResultModel
    /// Onboarding labels the value as a sample.
    var isSample = false
    /// True while a price is being looked up. It can arrive while this is on screen.
    var isPricing = false
    /// Asks for the reference. `nil` when no model was named.
    var onReference: (() -> Void)?

    var body: some View {
        VStack(spacing: AppTheme.Space.md) {
            if let reference = result.scan?.reference, let source = result.scan?.referenceSource {
                caption(source.caption(for: reference)).accessibilityIdentifier("scan-result-reference-status")
            }
            if let cents = result.estimatedMarketValueCents { worth(cents) } else { noEstimate }
            if let onReference, result.asksForCaseback { casebackRequest(onReference) }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private func caption(_ text: String) -> ScanCaption { ScanCaption(text) }

    private func casebackRequest(_ action: @escaping () -> Void) -> some View {
        VStack(spacing: AppTheme.Space.xs) {
            caption("Versions of this watch can differ in price. The number on the caseback tells them apart.")
            SecondaryButton(
                title: "Add the caseback number", systemImage: "text.viewfinder", accessibilityID: "scan-result-caseback", action: action
            )
        }
        .padding(.top, AppTheme.Space.xs)
    }

    private var noEstimate: some View {
        VStack(spacing: AppTheme.Space.xs) {
            Text(isPricing ? WatchValueCopy.looking : WatchValueCopy.none)
                .font(AppTheme.Typography.stepTitle)
                .tracking(AppTheme.Tracking.stepTitle)
                .foregroundStyle(AppTheme.ScanPage.ink)
                .accessibilityIdentifier("scan-result-value")
            caption(isPricing
                ? "This can take a minute. Save the watch now and the price will fill in by itself."
                : "You can still save it. The watch joins your collection without a price.")
            if isPricing, let reference = result.scan?.reference {
                caption("Looking for a price for \(reference)").accessibilityIdentifier("scan-reference-note")
            }
        }
    }

    private var basis: String {
        if isSample { return OnboardingCopy.revealCaption }
        if isTypical { return "Estimated from similar watches" }
        if let reference = result.scan?.reference { return "Estimate for \(reference)" }
        return sources.isEmpty ? "Worth about" : "Estimate"
    }

    private var isTypical: Bool { result.scan?.isTypicalPrice == true }

    private var sources: [PriceSource] { result.scan?.sources ?? [] }

    /// A range only counts when it has two ends.
    private var bounds: (low: Int, high: Int)? {
        guard let low = result.lowCents, let high = result.highCents, high > low else { return nil }
        return (low, high)
    }

    private func worth(_ cents: Int) -> some View {
        VStack(spacing: AppTheme.Space.sm) {
            VStack(spacing: AppTheme.Space.xxs) {
                caption(basis).accessibilityIdentifier("scan-result-basis")
                // Similar watches spread too widely for one number to stand alone.
                if isTypical, let bounds {
                    RollingPrice(cents: bounds.low, upToCents: bounds.high, size: 38)
                        .accessibilityIdentifier("scan-result-value")
                } else {
                    RollingPrice(cents: cents, size: 60)
                        .accessibilityIdentifier("scan-result-value")
                }
            }
            if let bounds { range(low: bounds.low, high: bounds.high, middle: cents) }
            if let sample = result.scan?.sampleCount.flatMap({ count in
                count > 0 ? (count == 1 ? "based on 1 listing" : "based on \(count) listings") : nil
            }) {
                caption(sample).accessibilityIdentifier("scan-result-sample")
            }
            if isTypical, let reference = result.scan?.reference {
                caption(isPricing
                    ? "Looking for a price for \(reference)"
                    : "No price for \(reference) yet, so this one is from similar watches.")
                    .accessibilityIdentifier("scan-reference-note")
            }
            PriceSourceLinks(sources: sources, pricedOn: result.scan?.pricedOn, hasOtherColors: result.scan?.hasOtherColors == true)
        }
    }

    private func range(low: Int, high: Int, middle: Int) -> some View {
        let share = min(max(CGFloat(middle - low) / CGFloat(high - low), 0), 1)
        return VStack(spacing: AppTheme.Space.xs) {
            Capsule()
                .fill(AppTheme.ScanPage.ink.opacity(0.22))
                .frame(height: 4)
                .overlay {
                    GeometryReader { proxy in
                        Circle()
                            .fill(AppTheme.ScanPage.ink)
                            .frame(width: 14, height: 14)
                            .position(x: 7 + (proxy.size.width - 14) * share, y: proxy.size.height / 2)
                    }
                }
                .padding(.vertical, 5)
            HStack(spacing: AppTheme.Space.xs) {
                if isTypical {
                    Text("Typical asking price").font(AppTheme.Typography.callout)
                    Text(CurrencyMath.formatUSD(cents: middle))
                } else {
                    Text(CurrencyMath.formatUSD(cents: low))
                    Spacer()
                    Text(sources.isEmpty ? "Usual range" : "Asking prices").font(AppTheme.Typography.callout)
                    Spacer()
                    Text(CurrencyMath.formatUSD(cents: high))
                }
            }
            .font(AppTheme.Typography.mono(size: 16, weight: .medium))
            .tracking(AppTheme.Tracking.numeric)
            .foregroundStyle(AppTheme.ScanPage.ink.opacity(0.75))
        }
        .padding(.horizontal, AppTheme.Space.md)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("scan-result-range")
    }
}

struct ScanCaption: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(AppTheme.Typography.callout)
            .foregroundStyle(AppTheme.ScanPage.ink.opacity(0.75))
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension WatchScanResultModel {
    /// Skippable: Continue stays where it is, and any reference settles it.
    var asksForCaseback: Bool { scan?.needsCaseback == true && scan?.reference == nil }

    /// "Green dial, steel case, fluted bezel".
    var facts: String {
        let kinds: [WatchScanAttributeKind] = scan == nil ? [.caseSize, .movement] : [.dialMaterial, .caseSize, .bezel]
        let words = attributes
            .filter { kinds.contains($0.kind) && $0.value != "—" }
            .map { "\($0.value.lowercased()) \($0.label.lowercased())" }
            .joined(separator: ", ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }
}

/// A smoothed value line. Red when the last value is below the first.
struct ValueTrend: View {
    let values: [Int]
    var lineWidth: CGFloat = 3
    /// Share of the line drawn so far.
    var progress: CGFloat = 1

    private var color: Color {
        (values.last ?? 0) < (values.first ?? 0) ? AppTheme.Color.negative : AppTheme.Color.positive
    }

    var body: some View {
        if values.count > 1 {
            TrendShape(values: values)
                .trim(from: 0, to: progress)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            .accessibilityHidden(true)
        }
    }
}

private struct TrendShape: Shape {
    let values: [Int]

    func path(in rect: CGRect) -> Path {
        guard let low = values.min(), let high = values.max(), values.count > 1 else { return Path() }
        let span = CGFloat(max(high - low, 1))
        let points = values.enumerated().map { index, value in
            CGPoint(
                x: rect.minX + rect.width * CGFloat(index) / CGFloat(values.count - 1),
                y: rect.maxY - rect.height * CGFloat(value - low) / span
            )
        }
        return Path { path in
            path.move(to: points[0])
            for (from, to) in zip(points, points.dropFirst()) {
                let middle = (from.x + to.x) / 2
                path.addCurve(to: to, control1: CGPoint(x: middle, y: from.y), control2: CGPoint(x: middle, y: to.y))
            }
        }
    }
}

/// A price, or a range, that counts up once and then moves to any new value.
struct RollingPrice: View {
    let cents: Int
    var upToCents: Int?
    var size: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Share of the real price shown. It starts close, so it never reads as a tiny amount.
    @State private var progress = 0.6

    var body: some View {
        RollingPriceText(low: Double(cents) * progress, high: upToCents.map { Double($0) * progress } ?? 0, isRange: upToCents != nil, size: size)
            .animation(isStill ? nil : AppTheme.Motion.priceRoll, value: [cents, upToCents ?? 0])
            .onAppear {
                guard !isStill else { return progress = 1 }
                withAnimation(AppTheme.Motion.priceRoll) { progress = 1 } completion: { Haptics.mediumImpact() }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(RollingPriceText.plain(low: cents, high: upToCents))
            .accessibilityAddTraits(.isStaticText)
    }

    private var isStill: Bool { reduceMotion || LaunchConfiguration.shortensScan }
}

/// Redrawn by the animation itself, so the digits keep pace with the screen.
private struct RollingPriceText: View, Animatable {
    var low: Double
    var high: Double
    let isRange: Bool
    let size: CGFloat

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(low, high) }
        set { (low, high) = (newValue.first, newValue.second) }
    }

    var body: some View {
        text
            .font(AppTheme.Typography.mono(size: size, weight: .bold))
            .tracking(AppTheme.Tracking.hero)
            .foregroundStyle(AppTheme.ScanPage.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }

    private var text: Text {
        guard isRange else { return Text(Self.dollars(low)) }
        return Text(Self.dollars(low))
            + Text(" to ").font(AppTheme.Typography.inter(size: size * 0.55, weight: .medium, relativeTo: .title)).tracking(size * 0.06)
            + Text(Self.dollars(high))
    }

    static func plain(low: Int, high: Int?) -> String {
        [low, high].compactMap { $0 }.map { CurrencyMath.formatUSD(cents: $0) }.joined(separator: " to ")
    }

    /// Whole dollars, so cents never flicker while the number rolls.
    private static func dollars(_ cents: Double) -> String { CurrencyMath.formatUSD(cents: Int(cents / 100) * 100) }
}

/// Secondary actions for the scan result, tucked under one row so the price page stays calm.
struct ScanDetailsTray: View {
    /// Why the scan named this watch.
    var rationale: String?
    let hasReference: Bool
    let hasPrice: Bool
    var onReference: (() -> Void)?
    var onReport: (() -> Void)?
    var onFix: (() -> Void)?
    var onClose: () -> Void

    var body: some View {
        EditTray(
            title: "Details and corrections",
            saveTitle: "Done",
            titleID: "scan-details-title",
            closeID: "scan-details-close",
            saveID: "scan-details-done",
            onClose: onClose,
            onSave: onClose
        ) {
            VStack(alignment: .leading, spacing: 0) {
                if let rationale, !rationale.isEmpty {
                    Text(rationale)
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, AppTheme.Space.xs)
                        .accessibilityIdentifier("scan-result-rationale")
                }
                if let onReference {
                    row(
                        title: hasReference ? "Change the reference" : "Know the reference?",
                        subtitle: "Enter the reference number for a tighter estimate.",
                        id: "scan-result-reference",
                        action: onReference
                    )
                }
                if let onReport {
                    row(
                        title: PriceReportCopy.link(hasPrice: hasPrice),
                        subtitle: "See what we read and which listings counted.",
                        id: "price-report-open",
                        action: onReport
                    )
                }
                if let onFix {
                    row(
                        title: "Not the right watch?",
                        subtitle: "Search the catalog by name instead.",
                        id: "scan-result-fix",
                        action: onFix
                    )
                }
            }
        }
    }

    private func row(title: String, subtitle: String, id: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.lightImpact()
            action()
        } label: {
            HStack(spacing: AppTheme.Space.md) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(AppTheme.Typography.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                    Text(subtitle)
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.Color.textTertiary)
            }
            .padding(.vertical, AppTheme.Space.md)
            .contentShape(Rectangle())
        }
        .buttonStyle(QuietButtonStyle())
        .accessibilityIdentifier(id)
    }
}
