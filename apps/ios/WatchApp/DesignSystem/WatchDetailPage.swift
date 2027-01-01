import SwiftUI
import UIKit

/// Change shown beside the price. Collection measures from cost, Wishlist from the chart range.
struct WatchDetailChange {
    var cents: Int
    var tenthsOfPercent: Int?
}

/// Shared page for one watch: a pinned header over the green stage, then a sheet with the name,
/// maker logo, price, chart, and the caller's own content. Collection and Wishlist both use it.
struct WatchDetailPage<Artwork: View, Actions: View, Content: View>: View {
    @Environment(\.dismiss) private var dismiss

    var brand: String?
    var model: String?
    var reference: String?
    /// `nil` hides the price, chart, and timeframes.
    var valueCents: Int?
    var locksMarketPrices: Bool = false
    var onUnlockPrices: (() -> Void)? = nil
    /// Says that a price is missing, rather than hidden.
    var missingValueText: String? = nil
    /// False when only today's price is known. The chart, its timeframes and the gain then stay away.
    var hasHistory = true
    var points: (PortfolioRange) -> [PortfolioPoint]
    var change: ([PortfolioPoint]) -> WatchDetailChange
    @ViewBuilder var artwork: Artwork
    @ViewBuilder var actions: Actions
    @ViewBuilder var content: Content

    @State private var scrubbedPoint: PortfolioPoint?
    @State private var range: PortfolioRange = .oneYear

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: AppTheme.Space.lg) {
                    stage
                    sheet
                }
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .background { WatchDetailStage().ignoresSafeArea() }
        .background { WatchDetailInteractivePopEnabler() }
        .watchHidesTabBar()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
    }

    /// Pinned over the stage, so the status bar and icons always sit on green.
    private var header: some View {
        HStack {
            BareHeaderIconButton(
                systemImage: "chevron.left",
                accessibilityID: "watch-detail-back",
                accessibilityLabel: "Back",
                foreground: AppTheme.WatchStage.ink
            ) {
                dismiss()
            }
            Spacer(minLength: 0)
            actions
        }
        .padding(.horizontal, AppTheme.Space.xs)
        .padding(.top, AppTheme.Space.xs)
    }

    /// The overlay pins the width, because collector photos scale to fill.
    private var stage: some View {
        Color.clear
            .frame(height: AppTheme.Layout.watchDetailHero)
            .overlay { artwork }
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
            .shadow(color: .black.opacity(0.45), radius: 18, y: 14)
            .padding(.horizontal, AppTheme.Space.md)
    }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            identity
                .padding(.horizontal, AppTheme.Space.md)
            if let valueCents {
                valuation(latestCents: valueCents, points: points(range))
            } else if let missingValueText {
                Text(missingValueText)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .padding(.horizontal, AppTheme.Space.md)
                    .padding(.top, AppTheme.Space.sm)
                    .accessibilityIdentifier("watch-detail-no-value")
            }
            content
                .padding(.top, AppTheme.Space.sm)
        }
        .padding(.top, AppTheme.Space.lg)
        .padding(.bottom, AppTheme.Space.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .top) {
            // Runs past the content so an overscroll never shows the stage below.
            UnevenRoundedRectangle(
                topLeadingRadius: AppTheme.WatchStage.sheetRadius,
                topTrailingRadius: AppTheme.WatchStage.sheetRadius,
                style: .continuous
            )
            .fill(AppTheme.Color.surface)
            .padding(.bottom, -AppTheme.WatchStage.sheetOverrun)
        }
    }

    private var identity: some View {
        HStack(alignment: .top, spacing: AppTheme.Space.sm) {
            VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                Text(WatchNameFormatting.displayTitle(brand: brand, model: model))
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityIdentifier("watch-detail-name")
                if let reference, !reference.isEmpty {
                    Text(reference)
                        .font(AppTheme.Typography.mono(size: 16, weight: .medium))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
            }
            Spacer(minLength: 0)
            if let logo = WatchmakerBrand.logoAssetName(forWatchBrand: brand) {
                BrandLogoView(assetName: logo, size: AppTheme.Layout.watchDetailBrandLogo)
            }
        }
    }

    @ViewBuilder
    private func valuation(latestCents: Int, points: [PortfolioPoint]) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            LockedPrice(
                locked: locksMarketPrices,
                unlock: { onUnlockPrices?() },
                hugsContent: false,
                lockSize: 13,
                accessibilityID: "price-unlock"
            ) {
                valueRow(latestCents: latestCents, change: change(points))
                    .padding(.horizontal, AppTheme.Space.md)
            }
            if hasHistory {
                PortfolioChartView(
                    points: points,
                    height: AppTheme.Layout.watchDetailChartHeight,
                    isNegative: PortfolioChartFormatting.isNegative(in: points),
                    selectedPoint: $scrubbedPoint,
                    accessibilityID: "watch-valuation-chart",
                    accessibilityLabel: "Watch value chart"
                )
                .allowsHitTesting(!locksMarketPrices)
            }
        }
        .padding(.top, AppTheme.Space.md)
        if hasHistory {
            EditorialRailRow(
                options: Array(PortfolioRange.allCases),
                selection: $range,
                title: { $0.rawValue },
                accessibilityID: { "watch-range-\($0.rawValue)" },
                fillsWidth: true
            )
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.xs)
        }
    }

    /// While a finger is on the chart, the price and the trailing slot show that
    /// point's value and date. Both slots keep their height.
    private func valueRow(latestCents: Int, change: WatchDetailChange) -> some View {
        HStack(alignment: .center, spacing: AppTheme.Space.sm) {
            MoneyText(
                cents: scrubbedPoint?.valueCents ?? latestCents,
                font: AppTheme.Typography.moneyLarge,
                accessibilityName: locksMarketPrices ? LockedPriceCopy.accessibilityLabel : nil
            )
                .tracking(AppTheme.Tracking.hero)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityIdentifier("watch-detail-value")
            Spacer(minLength: 0)
            ZStack(alignment: .trailing) {
                if hasHistory {
                    changeLabel(change)
                        .opacity(scrubbedPoint == nil ? 1 : 0)
                        .accessibilityHidden(scrubbedPoint != nil)
                }
                if let scrubbedPoint {
                    Text(PortfolioChartFormatting.scrubDateLabel(scrubbedPoint.date))
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .accessibilityIdentifier("watch-chart-selection")
                }
            }
            .font(AppTheme.Typography.mono(size: 14, weight: .medium))
            .monospacedDigit()
            .tracking(AppTheme.Tracking.numeric)
            .fixedSize()
        }
    }

    private func changeLabel(_ change: WatchDetailChange) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text(CurrencyMath.formatSignedUSD(cents: change.cents))
            if let percent = change.tenthsOfPercent {
                Text(CurrencyMath.formatPercent(tenthsOfPercent: percent))
            }
        }
        .foregroundStyle(change.cents >= 0 ? AppTheme.Color.positive : AppTheme.Color.negative)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("watch-detail-gain")
    }
}

/// Plain detail row. The sheet is already the surface, so rows never sit in a nested card.
struct WatchDetailRow: View {
    let title: String
    let value: String
    /// Off for words, which use Inter.
    var usesMono: Bool = true
    var showsDivider: Bool = true
    var accessibilityID: String? = nil
    /// Makes the whole row a button with a pencil after its value.
    var onEdit: (() -> Void)? = nil

    var body: some View {
        if let onEdit {
            Button(action: onEdit) {
                row.contentShape(Rectangle())
            }
            .buttonStyle(QuietButtonStyle())
            .accessibilityLabel(title)
            .accessibilityValue(value)
            .accessibilityHint("Edits this value")
            .accessibilityIdentifier(accessibilityID ?? "")
        } else {
            row
        }
    }

    private var row: some View {
        GroupedRow(title: title, showsDivider: showsDivider) {
            Text(value)
                .font(usesMono ? AppTheme.Typography.mono(size: 16, weight: .medium) : AppTheme.Typography.callout)
                .monospacedDigit()
                .tracking(usesMono ? AppTheme.Tracking.numeric : 0)
                .foregroundStyle(usesMono ? AppTheme.Color.textPrimary : AppTheme.Color.textSecondary)
                .multilineTextAlignment(.trailing)
                .accessibilityIdentifier(accessibilityID ?? "")
            if onEdit != nil {
                Image(systemName: "pencil")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppTheme.Color.accent)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// Links to the listings behind an online price. OpenAI's search terms ask for visible, clickable sources.
struct PriceSourceLinks: View {
    let sources: [PriceSource]
    var pricedOn: String?
    var hasOtherColors = false

    var body: some View {
        if !links.isEmpty {
            Text(sentence)
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .tint(AppTheme.Color.accent)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("price-sources")
        }
    }

    /// One link per site.
    private var links: [(site: String, url: URL)] {
        var seen = Set<String>()
        return sources.compactMap { source in
            guard let url = URL(string: source.url), ["https", "http"].contains(url.scheme),
                  seen.insert(source.site).inserted else { return nil }
            return (source.site, url)
        }
    }

    private var sentence: AttributedString {
        var text = AttributedString("Based on asking prices at ")
        for (index, link) in links.enumerated() {
            if index > 0 { text += AttributedString(index == links.count - 1 ? " and " : ", ") }
            var site = AttributedString(link.site)
            site.link = link.url
            site.underlineStyle = .single
            text += site
        }
        text += AttributedString(PriceAge.label(pricedOn).map { " on \($0)." } ?? ".")
        return hasOtherColors ? text + AttributedString(" Too few match your color, so other colors count too.") : text
    }
}

/// Deep green studio behind a watch on Watch Detail and onboarding. Same in Light and Dark.
struct WatchDetailStage: View {
    var body: some View {
        RadialGradient(
            colors: [AppTheme.WatchStage.core, AppTheme.WatchStage.mid, AppTheme.WatchStage.edge],
            center: UnitPoint(x: 0.5, y: 0.32),
            startRadius: 0,
            endRadius: 430
        )
        .accessibilityHidden(true)
    }
}

/// Restores the edge-swipe back gesture after the system back button is hidden
/// in favor of a bare chevron.
private struct WatchDetailInteractivePopEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        Controller()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

    private final class Controller: UIViewController, UIGestureRecognizerDelegate {
        private weak var previousDelegate: UIGestureRecognizerDelegate?

        override func viewDidLoad() {
            super.viewDidLoad()
            view.backgroundColor = .clear
            view.isUserInteractionEnabled = false
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let gesture = resolvedNavigationController?.interactivePopGestureRecognizer else { return }
            previousDelegate = gesture.delegate
            gesture.isEnabled = true
            gesture.delegate = self
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            guard let gesture = resolvedNavigationController?.interactivePopGestureRecognizer else { return }
            if gesture.delegate === self {
                gesture.delegate = previousDelegate
            }
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            (resolvedNavigationController?.viewControllers.count ?? 0) > 1
        }

        private var resolvedNavigationController: UINavigationController? {
            var current: UIViewController? = self
            while let controller = current {
                if let navigationController = controller.navigationController {
                    return navigationController
                }
                current = controller.parent
            }
            return nil
        }
    }
}
