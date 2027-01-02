import SwiftUI
import UIKit

/// The same adaptive Gallery canvas used by Collection, discovery, and watch detail.
struct ScanPageBackground: View {
    var body: some View { ScanStudioLight() }
}

/// Identity gets the stage; an explicitly requested valuation gets its own evidence layout.
struct WatchScanResultView: View {
    let result: WatchScanResultModel
    var photoData: Data?
    var casebackData: Data? = nil
    var photoNamespace: Namespace.ID? = nil
    var isSample = false
    var picture: WatchPicture? = nil
    var pictureState: ScanPictureState = .ready
    var onRetryPicture: (() -> Void)? = nil
    var isPricing = false
    var showsPrice = true
    var requiresPriceAccess = false
    var continueTitle = "Continue"
    var onRetryPrice: (() -> Void)? = nil
    var onSaveWithoutPrice: (() -> Void)? = nil
    var priceIssue: ScanPriceIssue? = nil
    var onReference: (() -> Void)? = nil
    var onReport: (() -> Void)? = nil
    var onFix: (() -> Void)? = nil
    var onClose: (() -> Void)? = nil
    var onInspect: ((String) -> Void)? = nil
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false
    @State private var showsDetails = false
    @State private var showsHistory = false
    @State private var inspectedPhoto: Data?
    @State private var inspectedPhotoTitle = ""

    private var hasDetails: Bool {
        onReference != nil || onReport != nil || onFix != nil || result.scan?.rationale?.isEmpty == false
    }

    private var watchFact: String? {
        WatchStoryFacts.resolve(serverFact: result.scan?.funFact, brand: result.brand, model: result.model)
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                    if showsPrice {
                        pricedIdentity(height: min(160, proxy.size.height * 0.25))
                        priceContent
                    } else {
                        VStack(spacing: AppTheme.Space.sm) {
                            GalleryWatchIdentity(
                                brand: result.brand,
                                model: result.displayName,
                                centered: true,
                                accessibilityID: "scan-result-name"
                            )
                            if let watchFact {
                                Text(watchFact)
                                    .font(AppTheme.Typography.callout)
                                    .foregroundStyle(AppTheme.Color.textSecondary)
                                    .lineSpacing(3)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: 360)
                                    .padding(.horizontal, AppTheme.Space.sm)
                                    .accessibilityIdentifier("scan-result-fun-fact")
                            }
                        }
                        .frame(maxWidth: .infinity)
                        artwork(height: max(220, min(330, proxy.size.height * 0.42)))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        if let scan = result.scan {
                            Text(ScanEvidenceCopy.summary(modelID: scan.modelID, reference: scan.reference))
                                .fixedSize(horizontal: false, vertical: true)
                                .font(AppTheme.Typography.caption)
                                .foregroundStyle(AppTheme.Color.textSecondary)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                                .accessibilityIdentifier("scan-identification-status")
                        }
                        if !galleryFacts.isEmpty { GalleryFactRow(facts: galleryFacts) }
                    }
                    supportingActions
                    if showsPrice { Spacer(minLength: 0) }
                }
                .padding(.horizontal, AppTheme.Space.lg)
                .padding(.top, AppTheme.Space.sm)
                .padding(.bottom, AppTheme.Space.md)
                .frame(minHeight: proxy.size.height, alignment: .top)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .mask { Rectangle().ignoresSafeArea(edges: .bottom) }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter(background: AppTheme.Color.canvas, bottomPadding: AppTheme.Space.lg) {
                if !showsPrice, requiresPriceAccess, continueTitle == "Find the price" {
                    Label("Price lookup requires a paid plan", systemImage: "lock")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .padding(.bottom, AppTheme.Space.xs)
                }
                if pictureState == .failed {
                    Text("The watch image couldn’t finish. Try again to continue.")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("scan-image-error")
                    PrimaryButton(title: "Try image again", accessibilityID: "scan-image-retry") {
                        onRetryPicture?()
                    }
                } else {
                    if let onRetryPrice {
                        TextLinkButton(title: "Try price again", accessibilityID: "scan-price-retry", action: onRetryPrice)
                            .frame(maxWidth: .infinity)
                    }
                    PrimaryButton(
                        title: showsPrice && result.estimatedMarketValueCents == nil ? "Continue without a price" : continueTitle,
                        accessibilityID: "scan-result-continue",
                        isEnabled: pictureState == .ready,
                        isLoading: pictureState == .generating,
                        loadingTitle: "Creating image…"
                    ) {
                        guard pictureState == .ready else { return }
                        onContinue()
                    }
                    if let onSaveWithoutPrice {
                        SecondaryButton(
                            title: "Save to collection",
                            accessibilityID: "scan-result-save",
                            isEnabled: pictureState == .ready
                        ) {
                            guard pictureState == .ready else { return }
                            onSaveWithoutPrice()
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if let onClose {
                HStack {
                    Spacer()
                    CloseIconButton(accessibilityID: "add-watch-close", action: onClose)
                }
                .padding(.horizontal, AppTheme.Space.md)
            }
        }
        .background { ScanPageBackground().ignoresSafeArea() }
        .customPopup(isPresented: $showsDetails, style: .tray, accessibilityID: "scan-details-tray") {
            ScanDetailsTray(
                hasReference: result.scan?.reference != nil,
                hasPrice: result.estimatedMarketValueCents != nil,
                rationale: result.scan?.rationale,
                frontPhoto: photoData,
                casebackPhoto: casebackData,
                evidenceSummary: result.scan.map { ScanEvidenceCopy.summary(modelID: $0.modelID, reference: $0.reference) },
                onReference: onReference.map { action in { showsDetails = false; action() } },
                onReport: (onReport != nil && !isPricing) ? { showsDetails = false; onReport?() } : nil,
                onFix: onFix.map { action in { showsDetails = false; action() } },
                onClose: { showsDetails = false },
                onPhotoInspect: { data, title in
                    showsDetails = false
                    inspectedPhotoTitle = title
                    inspectedPhoto = data
                }
            )
        }
        .customPopup(
            isPresented: Binding(get: { inspectedPhoto != nil }, set: { if !$0 { inspectedPhoto = nil; showsDetails = true } }),
            style: .fullScreen,
            accessibilityID: "scan-evidence-photo",
            showsCloseButton: false
        ) {
            if let inspectedPhoto {
                ScanEvidencePhotoViewer(data: inspectedPhoto, title: inspectedPhotoTitle) {
                    self.inspectedPhoto = nil
                    showsDetails = true
                }
            }
        }
        .customPopup(isPresented: $showsHistory, style: .tray, accessibilityID: "scan-history-tray") {
            EditTray(title: "About this watch", saveTitle: "Done", titleID: "scan-history-title", closeID: "scan-history-close", saveID: "scan-history-done", onClose: { showsHistory = false }, onSave: { showsHistory = false }) {
                Text(watchFact ?? "")
                    .font(AppTheme.Typography.body)
                    .lineSpacing(5)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("scan-result-fun-fact")
            }
        }
        .task {
            withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion)) { isShown = true }
            onInspect?(watchFact == nil ? "fact_unavailable" : "fact_shown")
        }
    }

    private func pricedIdentity(height: CGFloat) -> some View {
        VStack(spacing: AppTheme.Space.md) {
            GalleryWatchIdentity(
                brand: result.brand,
                model: result.displayName,
                centered: true,
                font: AppTheme.Typography.title3,
                accessibilityID: "scan-result-name"
            )
            artwork(height: height)
                .frame(maxWidth: .infinity)
        }
    }

    private func artwork(height: CGFloat) -> some View {
        Group {
            if pictureState != .ready, let photoData {
                ScanCapturedPhoto(data: photoData, size: min(height, 290), namespace: photoNamespace)
            } else {
                WatchArtworkView(
                    brand: result.brand,
                    reference: result.referenceNumber,
                    slug: result.sample?.id,
                    picture: picture,
                    ownPhoto: photoData,
                    size: height,
                    ownPhotoSize: min(height, 290),
                    presentation: .plain
                )
            }
        }
        .animation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion), value: pictureState)
        .frame(height: height)
        .shadow(color: .black.opacity(0.14), radius: 12, x: 4, y: 10)
        .scaleEffect(isShown || reduceMotion ? 1 : 0.96)
        .opacity(isShown ? 1 : 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(result.displayName)
        .accessibilityIdentifier("scan-result-watch")
        .modifier(ScanWatchContinuity(namespace: photoNamespace))
    }

    private var galleryFacts: [GalleryFactRow.Fact] {
        let kinds: [WatchScanAttributeKind] = [.dialMaterial, .caseSize, .bezel, .movement, .strap]
        return Array(kinds.compactMap { kind -> GalleryFactRow.Fact? in
            guard let attribute = result.attributes.first(where: { $0.kind == kind }),
                  !attribute.value.isEmpty, attribute.value != "—" else { return nil }
            let title = kind == .dialMaterial ? "Dial" : attribute.label
            let value = kind == .dialMaterial ? attribute.value.components(separatedBy: " / ")[0] : attribute.value
            return GalleryFactRow.Fact(title: title, value: value)
        }.prefix(3))
    }

    @ViewBuilder
    private var priceContent: some View {
        if let cents = result.estimatedMarketValueCents {
            worth(cents)
        } else {
            VStack(spacing: AppTheme.Space.sm) {
                Text(priceIssue?.title ?? WatchValueCopy.none)
                    .font(AppTheme.Typography.stepTitle)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityIdentifier("scan-result-value")
                caption(priceIssue?.message ?? "We couldn’t find enough pricing evidence this time. Try again, or continue with your watch’s details.")
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 160)
        }
    }

    private var supportingActions: some View {
        VStack(spacing: 0) {
            if showsPrice, let onReport, !isPricing {
                actionRow("See the price evidence", symbol: "magnifyingglass", id: "scan-price-evidence") {
                    onInspect?("price_evidence")
                    onReport()
                }
            }
            if hasDetails {
                actionRow("Why this match", symbol: "info.circle", id: "scan-result-details") {
                    onInspect?("identification")
                    showsDetails = true
                }
            }
            if showsPrice, watchFact != nil {
                actionRow("About this watch", symbol: nil, id: "scan-result-history", quiet: true) {
                    onInspect?("history")
                    showsHistory = true
                }
            }
        }
    }

    private func actionRow(_ title: String, symbol: String?, id: String, quiet: Bool = false, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.lightImpact()
            action()
        } label: {
            HStack(spacing: AppTheme.Space.xs) {
                if let symbol { Image(systemName: symbol).font(.system(size: 14, weight: .regular)) }
                Text(title).font(quiet ? AppTheme.Typography.feedMeta : AppTheme.Typography.sectionTitle)
                Spacer(minLength: AppTheme.Space.sm)
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .regular))
            }
            .foregroundStyle(quiet ? AppTheme.Color.textSecondary : AppTheme.Color.textPrimary)
            .frame(minHeight: AppTheme.TapTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(QuietButtonStyle())
        .accessibilityIdentifier(id)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(AppTheme.Typography.feedMeta)
            .foregroundStyle(AppTheme.Color.textSecondary)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var basis: String {
        if isSample { return OnboardingCopy.revealCaption }
        if isTypical { return "Estimated from similar watches" }
        if let reference = result.scan?.reference { return "Estimate for \(reference)" }
        return sources.isEmpty ? "Worth about" : "Estimated asking price"
    }
    private var isTypical: Bool { result.scan?.isTypicalPrice == true }
    private var sources: [PriceSource] { result.scan?.sources ?? [] }
    private var bounds: (low: Int, high: Int)? {
        guard let low = result.lowCents, let high = result.highCents, high > low else { return nil }
        return (low, high)
    }

    private func worth(_ cents: Int) -> some View {
        VStack(spacing: AppTheme.Space.lg) {
            VStack(spacing: AppTheme.Space.sm) {
                caption(basis).accessibilityIdentifier("scan-result-basis")
                if isTypical, let bounds {
                    Text("\(CurrencyMath.formatUSD(cents: bounds.low))–\(CurrencyMath.formatUSD(cents: bounds.high))")
                        .font(AppTheme.Typography.inter(size: 36, weight: .medium, relativeTo: .largeTitle))
                        .accessibilityLabel("\(CurrencyMath.formatUSD(cents: bounds.low)) to \(CurrencyMath.formatUSD(cents: bounds.high))")
                        .accessibilityIdentifier("scan-result-value")
                } else {
                    Text(CurrencyMath.formatUSD(cents: cents))
                        .font(AppTheme.Typography.inter(size: 40, weight: .medium, relativeTo: .largeTitle))
                        .accessibilityIdentifier("scan-result-value")
                }
                if let count = result.scan?.sampleCount, count > 0 {
                    caption(count == 1 ? "based on 1 listing" : "based on \(count) listings")
                        .accessibilityIdentifier("scan-result-sample")
                }
            }
            if let bounds { range(low: bounds.low, high: bounds.high, middle: cents) }
            if isTypical, let reference = result.scan?.reference {
                caption(isPricing ? "Looking for a price for \(reference)" : "No price for \(reference) yet, so this one is from similar watches.")
                    .accessibilityIdentifier("scan-reference-note")
            }
            PriceSourceLinks(sources: sources, pricedOn: result.scan?.pricedOn, hasOtherColors: result.scan?.hasOtherColors == true)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, AppTheme.Space.xs)
    }

    private func range(low: Int, high: Int, middle: Int) -> some View {
        let share = min(max(CGFloat(middle - low) / CGFloat(high - low), 0), 1)
        return VStack(spacing: AppTheme.Space.md) {
            HairlineDivider()
            HStack {
                caption("Asking prices")
                Spacer()
                caption("USD")
            }
            Capsule()
                .fill(AppTheme.Color.hairline)
                .frame(height: 3)
                .overlay {
                    GeometryReader { proxy in
                        Circle().fill(AppTheme.Color.accent).frame(width: 9, height: 9)
                            .position(x: 5 + max(0, proxy.size.width - 10) * share, y: 1.5)
                    }
                }
                .padding(.vertical, 4)
            HStack {
                if isTypical {
                    caption("Typical asking price")
                    Spacer()
                    Text(CurrencyMath.formatUSD(cents: middle))
                } else {
                    Text(CurrencyMath.formatUSD(cents: low))
                    Spacer()
                    Text(CurrencyMath.formatUSD(cents: high))
                }
            }
            .font(AppTheme.Typography.mono(size: 13, weight: .medium))
            .foregroundStyle(AppTheme.Color.textSecondary)
            HairlineDivider()
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("scan-result-range")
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
            .font(AppTheme.Typography.inter(size: size, weight: .medium, relativeTo: .largeTitle))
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
private struct ScanDetailsTray: View {
    let hasReference: Bool
    let hasPrice: Bool
    var rationale: String? = nil
    var frontPhoto: Data? = nil
    var casebackPhoto: Data? = nil
    var evidenceSummary: String? = nil
    var onReference: (() -> Void)?
    var onReport: (() -> Void)?
    var onFix: (() -> Void)?
    var onClose: () -> Void
    var onPhotoInspect: (Data, String) -> Void

    var body: some View {
        EditTray(
            title: "Why this match",
            saveTitle: "Done",
            titleID: "scan-details-title",
            closeID: "scan-details-close",
            saveID: "scan-details-done",
            onClose: onClose,
            onSave: onClose
        ) {
            VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                if frontPhoto != nil || casebackPhoto != nil {
                    ScanEvidencePhotos(front: frontPhoto, caseback: casebackPhoto, onInspect: onPhotoInspect)
                        .padding(.bottom, AppTheme.Space.sm)
                }
                if let evidenceSummary {
                    Text(evidenceSummary)
                        .font(AppTheme.Typography.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let rationale, !rationale.isEmpty {
                    Text(rationale)
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, AppTheme.Space.sm)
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
