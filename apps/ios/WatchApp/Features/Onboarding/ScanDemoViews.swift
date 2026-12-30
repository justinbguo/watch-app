import SwiftUI
import UIKit

/// The payoff after a scan. Labels land on the watch under a rolling price, then the watch lifts
/// and a sheet rises with what it is worth.
struct WatchScanResultView: View {
    let result: WatchScanResultModel
    var photoData: Data?
    /// Onboarding labels the value as a sample.
    var isSample = false
    /// The newest picture for a scan. It can arrive while this screen is open.
    var picture: WatchPicture? = nil
    /// True while a price is being looked up. It can arrive while this screen is open.
    var isPricing = false
    /// Asks for the reference. `nil` when no model was named.
    var onReference: (() -> Void)? = nil
    /// Shows the steps behind the price. `nil` for a sample.
    var onReport: (() -> Void)? = nil
    /// Opens Search. `nil` for a watch the person picked by name.
    var onFix: (() -> Void)? = nil
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var labelCount = 0
    @State private var isDetailed = false

    /// Labels need a cutout to point at, room to sit, and a reader who is not racing a timer.
    private var showsReveal: Bool {
        artworkSample != nil && result.estimatedMarketValueCents != nil && !isTypical && !isVoiceOverOn && !typeSize.isAccessibilitySize
    }

    private var artworkSample: SampleWatchReference? {
        if result.scan != nil { return picture?.bundledID.flatMap { WatchCatalog.reference(id: $0) } }
        return result.sample.flatMap { WatchCatalog.bundledArtworkID(for: $0) == nil ? nil : $0 }
    }

    var body: some View {
        StageOverSheet {
            VStack(spacing: 0) {
                if isDetailed { name.transition(.opacity) }
                stage
            }
            if isDetailed {
                sheet
                    // Moves the text and its background as one piece.
                    .geometryGroup()
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { showDetails() }
        .task { await reveal() }
    }

    // MARK: Stage

    private var stage: some View {
        VStack(spacing: AppTheme.Space.sm) {
            if !isDetailed && showsReveal {
                VStack(spacing: AppTheme.Space.xxs) {
                    Text(result.displayName)
                        .font(AppTheme.Typography.headline)
                        .opacity(0.8)
                    WatchScanOdometerText(
                        targetCents: result.estimatedMarketValueCents ?? 0,
                        font: AppTheme.Typography.mono(size: 60, weight: .bold)
                    )
                    if isSample {
                        Text(OnboardingCopy.revealCaption)
                            .font(AppTheme.Typography.caption)
                            .opacity(0.75)
                    }
                }
                .multilineTextAlignment(.center)
                .foregroundStyle(AppTheme.WatchStage.ink)
                .padding(.horizontal, AppTheme.Space.xl)
                .transition(.opacity)
            }
            GeometryReader { proxy in
                let watchHeight = isDetailed ? proxy.size.height : min(proxy.size.height, proxy.size.width * 1.1)
                ZStack {
                    if !isDetailed && showsReveal {
                        ValueTrend(values: result.historicalValues, isFilled: true)
                            .frame(height: proxy.size.height * 0.45)
                            .environment(\.colorScheme, .dark)
                            .transition(.opacity)
                    }
                    // The cutout sits in a square that can be wider than the screen.
                    Color.clear.overlay { watch(height: watchHeight, width: proxy.size.width) }
                    if !isDetailed && showsReveal {
                        labels(in: proxy.size, watchHeight: watchHeight).transition(.opacity)
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
        }
        .padding(.vertical, AppTheme.Space.md)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(result.displayName)
        .accessibilityIdentifier("scan-result-watch")
    }

    @ViewBuilder
    private func watch(height: CGFloat, width: CGFloat) -> some View {
        if let artworkSample {
            CatalogWatchArtwork(sample: artworkSample, size: height)
                .shadow(color: .black.opacity(0.45), radius: 20, y: 14)
                .environment(\.colorScheme, .dark)
        } else {
            WatchArtworkView(
                brand: result.brand,
                reference: result.referenceNumber,
                picture: picture,
                ownPhoto: photoData,
                size: max(0, min(height, width - AppTheme.Space.xl * 2)),
                presentation: .plain
            )
            .environment(\.colorScheme, .dark)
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
            label(.reference, "Reference", CGPoint(x: 0.16, y: -0.2), isLeading: false, y: 0.1),
            label(.caseSize, "Case", CGPoint(x: 0.34, y: 0.07), isLeading: false, y: 0.8),
            label(.movement, "Movement", CGPoint(x: -0.12, y: 0.08), isLeading: true, y: 0.87),
            label(.bezel, "Bezel", CGPoint(x: 0.2, y: -0.17), isLeading: false, y: 0.1),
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
                    .scaleEffect(isShown ? 1 : 0)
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

    private var name: some View {
        HStack(spacing: AppTheme.Space.sm) {
            if let logo = WatchmakerBrand.logoAssetName(forWatchBrand: result.brand) {
                BrandLogoView(assetName: logo, size: 44)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(result.displayName)
                    .font(AppTheme.Typography.stepTitle)
                    .tracking(AppTheme.Tracking.stepTitle)
                    .foregroundStyle(AppTheme.WatchStage.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("scan-result-name")
                if !result.referenceNumber.isEmpty {
                    Text(result.referenceNumber)
                        .font(AppTheme.Typography.mono(size: 14, weight: .medium))
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.WatchStage.ink.opacity(0.8))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, AppTheme.Space.lg)
        // Add Watch puts its close button in this corner.
        .padding(.trailing, AppTheme.Space.lg + 44)
        .padding(.top, AppTheme.Space.lg)
        .environment(\.colorScheme, .dark)
    }

    // MARK: Sheet

    private var sheet: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .vertical) {
                details
                ScrollView { details }.scrollIndicators(.hidden)
            }
            OnboardingFooter(background: AppTheme.Color.surface) {
                if isSample {
                    Text(OnboardingCopy.revealCaption)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .padding(.bottom, AppTheme.Space.xs)
                }
                PrimaryButton(title: "Continue", accessibilityID: "scan-result-continue", action: onContinue)
                if let onFix {
                    TextLinkButton(title: "Not the right watch?", accessibilityID: "scan-result-fix", action: onFix)
                        .padding(.top, AppTheme.Space.xs)
                }
            }
        }
        .background {
            UnevenRoundedRectangle(
                topLeadingRadius: AppTheme.WatchStage.sheetRadius,
                topTrailingRadius: AppTheme.WatchStage.sheetRadius,
                style: .continuous
            )
            .fill(AppTheme.Color.surface)
            // Runs past the screen edge, so no strip shows while the sheet settles.
            .padding(.bottom, -AppTheme.WatchStage.sheetOverrun)
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
            if let cents = result.estimatedMarketValueCents { worth(cents) } else { noEstimate }
            if onReference != nil || onReport != nil {
                VStack(alignment: .leading, spacing: 0) {
                    referenceLine
                    if let onReport, !isPricing {
                        TextLinkButton(title: PriceReportCopy.link(hasPrice: result.estimatedMarketValueCents != nil), accessibilityID: "price-report-open", action: onReport)
                    }
                }
            }
            HStack(alignment: .top, spacing: AppTheme.Space.sm) {
                ForEach(facts) { attribute in
                    VStack(spacing: 2) {
                        Text(attribute.value)
                            .font(AppTheme.Typography.watchRowTitle)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                        Text(attribute.label)
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(.horizontal, AppTheme.Space.lg)
        .padding(.top, AppTheme.Space.lg)
        .padding(.bottom, AppTheme.Space.md)
    }

    private var facts: [WatchScanAttribute] {
        let kinds: [WatchScanAttributeKind] = result.scan == nil
            ? [.caseSize, .movement, .year]
            : [.dialMaterial, .caseSize, .bezel, .strap]
        return result.attributes.filter { kinds.contains($0.kind) && $0.value != "—" }
    }

    private var noEstimate: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
            Text(isPricing ? WatchValueCopy.looking : WatchValueCopy.none)
                .font(AppTheme.Typography.title)
                .tracking(AppTheme.Tracking.title)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .accessibilityIdentifier("scan-result-value")
            Text(isPricing
                ? "This can take a minute. Save the watch now and the price will fill in by itself."
                : "You can still save it. The watch joins your collection without a price.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// One optional question. The price already stands without an answer.
    @ViewBuilder
    private var referenceLine: some View {
        if let onReference {
            VStack(alignment: .leading, spacing: 0) {
                TextLinkButton(
                    title: result.scan?.reference == nil ? "Know the reference?" : "Change the reference",
                    accessibilityID: "scan-result-reference",
                    action: onReference
                )
                if let reference = result.scan?.reference, isPricing || isTypical {
                    Text(isPricing ? "Looking for a price for \(reference)" : "No price for \(reference) yet, so this one is from similar watches.")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("scan-reference-note")
                }
            }
        }
    }

    private var basis: String {
        if isTypical { return "Estimated from similar watches" }
        if let reference = result.scan?.reference { return "Estimate for \(reference)" }
        return sources.isEmpty ? "Worth about" : "Estimate"
    }

    private var isTypical: Bool { result.scan?.isTypicalPrice == true }

    private var sources: [PriceSource] { result.scan?.sources ?? [] }

    private func worth(_ cents: Int) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
            HStack(alignment: .bottom, spacing: AppTheme.Space.md) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(basis)
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .accessibilityIdentifier("scan-result-basis")
                    Text(headline(cents))
                        .font(AppTheme.Typography.mono(size: isTypical ? 34 : 44, weight: .bold))
                        .tracking(AppTheme.Tracking.hero)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityIdentifier("scan-result-value")
                }
                .layoutPriority(1)
                if !isTypical {
                    ValueTrend(values: result.historicalValues)
                        .frame(minWidth: 64, maxWidth: .infinity)
                        .frame(height: 44)
                        .padding(.bottom, AppTheme.Space.xs)
                }
            }
            if let low = result.lowCents, let high = result.highCents, high > low {
                range(low: low, high: high, middle: cents, at: CGFloat(cents - low) / CGFloat(high - low))
            }
            PriceSourceLinks(sources: sources, pricedOn: result.scan?.pricedOn, hasOtherColors: result.scan?.hasOtherColors == true)
        }
    }

    /// Similar watches spread too widely for one number to stand alone.
    private func headline(_ cents: Int) -> String {
        guard isTypical, let low = result.lowCents, let high = result.highCents, high > low else { return CurrencyMath.formatUSD(cents: cents) }
        return "\(CurrencyMath.formatUSD(cents: low)) to \(CurrencyMath.formatUSD(cents: high))"
    }

    private func range(low: Int, high: Int, middle: Int, at share: CGFloat) -> some View {
        VStack(spacing: AppTheme.Space.xs) {
            Capsule()
                .fill(LinearGradient(
                    colors: [AppTheme.Color.stroke, AppTheme.Color.accent.opacity(0.7), AppTheme.Color.stroke],
                    startPoint: .leading,
                    endPoint: .trailing
                ))
                .frame(height: 8)
                .overlay {
                    GeometryReader { proxy in
                        Circle()
                            .fill(AppTheme.Color.accent)
                            .frame(width: 20, height: 20)
                            .overlay { Circle().stroke(AppTheme.Color.surface, lineWidth: 4) }
                            .position(x: 10 + (proxy.size.width - 20) * share, y: proxy.size.height / 2)
                    }
                }
                .padding(.vertical, 6)
            HStack {
                if isTypical {
                    Text("Typical asking price").font(AppTheme.Typography.caption)
                    Spacer()
                    Text(CurrencyMath.formatUSD(cents: middle))
                } else {
                    Text(CurrencyMath.formatUSD(cents: low))
                    Spacer()
                    Text(sources.isEmpty ? "Usual range" : "Asking prices").font(AppTheme.Typography.caption)
                    Spacer()
                    Text(CurrencyMath.formatUSD(cents: high))
                }
            }
            .font(AppTheme.Typography.mono(size: 13, weight: .medium))
            .tracking(AppTheme.Tracking.numeric)
            .foregroundStyle(AppTheme.Color.textSecondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("scan-result-range")
    }

    // MARK: Motion

    private func reveal() async {
        guard showsReveal else { return showDetails() }
        let beat = LaunchConfiguration.scanRevealBeatNanoseconds
        try? await Task.sleep(nanoseconds: beat)
        for index in watchLabels.indices {
            if Task.isCancelled || isDetailed { return }
            Haptics.lightImpact()
            withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.press, reduceMotion: reduceMotion)) { labelCount = index + 1 }
            try? await Task.sleep(nanoseconds: beat)
        }
        // Time to read the last label before the sheet covers it.
        try? await Task.sleep(nanoseconds: beat * 3)
        if !Task.isCancelled { showDetails() }
    }

    private func showDetails() {
        guard !isDetailed else { return }
        Haptics.mediumImpact()
        withAnimation(reduceMotion ? AppTheme.Motion.quick : .spring(response: 0.6, dampingFraction: 0.86)) { isDetailed = true }
    }
}

/// Sizes the sheet first and gives the stage the rest. A `VStack` splits the height evenly while the sheet arrives.
private struct StageOverSheet: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var stageHeight = bounds.height
        if subviews.count > 1 {
            let available = bounds.height - AppTheme.Layout.scanResultStageMinimum
            let height = min(subviews[1].sizeThatFits(ProposedViewSize(width: bounds.width, height: available)).height, available)
            stageHeight -= height
            subviews[1].place(
                at: CGPoint(x: bounds.minX, y: bounds.minY + stageHeight),
                proposal: ProposedViewSize(width: bounds.width, height: height)
            )
        }
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: stageHeight))
    }
}

/// A smoothed value line. Red when the last value is below the first.
struct ValueTrend: View {
    let values: [Int]
    var lineWidth: CGFloat = 3
    /// Share of the line drawn so far.
    var progress: CGFloat = 1
    var isFilled = false

    private var color: Color {
        (values.last ?? 0) < (values.first ?? 0) ? AppTheme.Color.negative : AppTheme.Color.positive
    }

    var body: some View {
        if values.count > 1 {
            ZStack {
                if isFilled {
                    TrendShape(values: values, isClosed: true)
                        .fill(LinearGradient(colors: [color.opacity(0.3), .clear], startPoint: .top, endPoint: .bottom))
                }
                TrendShape(values: values, isClosed: false)
                    .trim(from: 0, to: progress)
                    .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            }
            .accessibilityHidden(true)
        }
    }
}

private struct TrendShape: Shape {
    let values: [Int]
    let isClosed: Bool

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
            guard isClosed else { return }
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY * 1.3))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY * 1.3))
            path.closeSubpath()
        }
    }
}

struct WatchScanOdometerText: View {
    let targetCents: Int
    var font = AppTheme.Typography.moneyLarge

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var displayedCents = WatchScanOdometer.startCents
    @State private var landed = false

    var body: some View {
        Text(WatchScanOdometer.formattedUSD(cents: displayedCents))
            .font(font)
            .monospacedDigit()
            .tracking(AppTheme.Tracking.hero)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .onAppear(perform: roll)
            .accessibilityLabel(WatchScanOdometer.formattedUSD(cents: targetCents))
    }

    private func roll() {
        let target = WatchScanOdometer.clampedTarget(targetCents)
        if reduceMotion || LaunchConfiguration.isUITestMode {
            displayedCents = target
            return
        }
        displayedCents = WatchScanOdometer.startCents
        landed = false
        let frames = 36
        Task {
            for frame in 1...frames {
                let progress = Double(frame) / Double(frames)
                try? await Task.sleep(nanoseconds: UInt64((WatchScanOdometer.duration / Double(frames)) * 1_000_000_000))
                await MainActor.run {
                    displayedCents = WatchScanOdometer.displayedCents(progress: progress, targetCents: target)
                }
            }
            await MainActor.run {
                displayedCents = target
                if !landed {
                    landed = true
                    Haptics.mediumImpact()
                }
            }
        }
    }
}

/// Full-watch hero that always scales to fit. Catalog PNGs and photos keep
/// the dial, case, and strap visible instead of filling a short crop.
struct WatchScanHeroArtwork: View {
    var sample: SampleWatchReference? = nil
    var photoData: Data? = nil
    var size: CGFloat
    var fillsWidth: Bool = true
    /// Crops a photo to fill the frame instead of showing all of it.
    var fillsPhoto = false

    var body: some View {
        Group {
            if let photoData, let image = UIImage(data: photoData) {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: fillsPhoto ? .fill : .fit)
            } else if let sample {
                WatchArtworkView(sample: sample, size: size, presentation: .plain)
            }
        }
        .frame(maxWidth: fillsWidth ? .infinity : size)
        .frame(width: fillsWidth ? nil : size, height: size)
        .accessibilityHidden(true)
    }
}
