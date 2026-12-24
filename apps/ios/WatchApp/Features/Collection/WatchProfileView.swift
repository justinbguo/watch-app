import SwiftUI
import UIKit

struct WatchProfileView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    let watch: Watch

    @State private var showEdit = false
    @State private var showDeleteConfirm = false
    @State private var scrubbedPoint: PortfolioPoint?
    @State private var range: PortfolioRange = .oneYear

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: AppTheme.Space.lg) {
                    artwork
                    sheet
                }
            }
            .scrollIndicators(.hidden)
        }
        .background { WatchDetailStage().ignoresSafeArea() }
        .watchHidesTabBar()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .background {
            WatchDetailInteractivePopEnabler()
            if showEdit {
                Color.clear.watchHidesTabBar()
            }
        }
        .alert("Delete this watch?", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) {
                try? appState.deleteWatch(id: current.id)
                dismiss()
            }
            .accessibilityIdentifier("watch-delete-confirm")
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the watch and its sample valuations from this device.")
        }
        .customPopup(
            isPresented: $showEdit,
            style: .fullCard,
            accessibilityID: "edit-watch-popup",
            closeAccessibilityID: "edit-watch-popup-close",
            showsCloseButton: false
        ) {
            EditWatchSheet(watch: current)
        }
    }

    private var current: Watch {
        appState.watches.first(where: { $0.id == watch.id }) ?? watch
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
            BareHeaderIconButton(
                systemImage: "pencil",
                accessibilityID: "watch-edit",
                accessibilityLabel: "Edit watch",
                foreground: AppTheme.WatchStage.ink
            ) {
                showEdit = true
            }
            BareHeaderIconButton(
                systemImage: "trash",
                accessibilityID: "watch-delete",
                accessibilityLabel: "Remove from collection",
                foreground: AppTheme.WatchStage.destructive
            ) {
                showDeleteConfirm = true
            }
        }
        .padding(.horizontal, AppTheme.Space.xs)
        .padding(.top, AppTheme.Space.xs)
    }

    /// The overlay pins the width, because collector photos scale to fill.
    private var artwork: some View {
        Color.clear
            .frame(height: AppTheme.Layout.watchDetailHero)
            .overlay {
                WatchArtworkView(
                    watch: current,
                    size: AppTheme.Layout.watchDetailHero,
                    presentation: .hero,
                    photoData: current.photoPaths.first.flatMap { appState.photoData(for: $0) }
                )
            }
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
            .shadow(color: .black.opacity(0.45), radius: 18, y: 14)
            .padding(.horizontal, AppTheme.Space.md)
    }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            identity
                .padding(.horizontal, AppTheme.Space.md)
            if let value = appState.latestValuation(for: current.id) {
                valueRow(latestCents: value.estimatedValueCents)
                    .padding(.horizontal, AppTheme.Space.md)
                    .padding(.top, AppTheme.Space.md)
                PortfolioChartView(
                    points: chartPoints,
                    height: AppTheme.Layout.watchDetailChartHeight,
                    isNegative: PortfolioChartFormatting.isNegative(in: chartPoints),
                    selectedPoint: $scrubbedPoint,
                    accessibilityID: "watch-valuation-chart",
                    accessibilityLabel: "Watch value chart"
                )
                .padding(.top, AppTheme.Space.xs)
                EditorialRailRow(
                    options: Array(PortfolioRange.allCases),
                    selection: $range,
                    title: { $0.rawValue },
                    accessibilityID: { "watch-range-\($0.rawValue)" },
                    fillsWidth: true
                )
                .padding(.horizontal, AppTheme.Space.md)
            }
            details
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
                Text(WatchNameFormatting.displayTitle(brand: current.brand, model: current.model))
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityIdentifier("watch-detail-name")
                if let reference = current.reference, !reference.isEmpty {
                    Text(reference)
                        .font(AppTheme.Typography.mono(size: 16, weight: .medium))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
            }
            Spacer(minLength: 0)
            if let logo = WatchmakerBrand.logoAssetName(forWatchBrand: current.brand) {
                BrandLogoView(assetName: logo, size: AppTheme.Layout.watchDetailBrandLogo)
            }
        }
    }

    /// While a finger is on the chart, the price and the trailing slot show that
    /// point's value and date. Both slots keep their height.
    private func valueRow(latestCents: Int) -> some View {
        HStack(alignment: .center, spacing: AppTheme.Space.sm) {
            MoneyText(cents: scrubbedPoint?.valueCents ?? latestCents, font: AppTheme.Typography.moneyLarge)
                .tracking(AppTheme.Tracking.hero)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityIdentifier("watch-detail-value")
            Spacer(minLength: 0)
            ZStack(alignment: .trailing) {
                gainLabel
                    .opacity(scrubbedPoint == nil ? 1 : 0)
                    .accessibilityHidden(scrubbedPoint != nil)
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

    private var gainLabel: some View {
        let gain = PortfolioAggregator.gainLossCents(for: current, valuations: appState.valuations)
        let percent = PortfolioAggregator.gainLossTenthsOfPercent(for: current, valuations: appState.valuations)
        return VStack(alignment: .trailing, spacing: 2) {
            Text(CurrencyMath.formatSignedUSD(cents: gain))
            if let percent {
                Text(CurrencyMath.formatPercent(tenthsOfPercent: percent))
            }
        }
        .foregroundStyle(gain >= 0 ? AppTheme.Color.positive : AppTheme.Color.negative)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("watch-detail-gain")
    }

    private var chartPoints: [PortfolioPoint] {
        PortfolioAggregator.portfolioSeries(
            watches: [current],
            valuations: appState.valuations,
            range: range
        )
    }

    /// Plain rows. The sheet is already the surface, so no nested card.
    private var details: some View {
        VStack(spacing: 0) {
            detailRow("Cost basis", current.costCents.map { CurrencyMath.formatUSD(cents: $0) } ?? "—")
            detailRow("Purchased", purchaseDateLabel)
            detailRow("Box", boxLabel)
            detailRow("Papers", papersLabel)
            detailRow("Reference match", referenceMatchLabel)
            detailRow("Condition", current.condition ?? "—")
            detailRow(
                "Wears",
                "\(appState.wearLogs(for: current.id).count)",
                showsDivider: current.personalNotes?.isEmpty == false,
                accessibilityID: "watch-detail-wears"
            )
            if let notes = current.personalNotes, !notes.isEmpty {
                detailRow("Notes", notes, showsDivider: false)
            }
        }
    }

    private var purchaseDateLabel: String {
        guard let date = current.monthBought else { return "—" }
        return date.formatted(Date.FormatStyle().month(.abbreviated).day().year())
    }

    private var boxLabel: String {
        switch current.hasBox {
        case .some(true): return "Yes"
        case .some(false): return "No"
        case .none: return "Unknown"
        }
    }

    private var papersLabel: String {
        switch current.hasPapers {
        case .some(true): return "Yes"
        case .some(false): return "No"
        case .none: return "Unknown"
        }
    }

    private var referenceMatchLabel: String {
        guard let confidence = current.identificationConfidence, confidence > 0 else {
            return "—"
        }
        return "\(Int((confidence * 100).rounded()))%"
    }

    private func detailRow(
        _ title: String,
        _ value: String,
        showsDivider: Bool = true,
        accessibilityID: String? = nil
    ) -> some View {
        GroupedRow(title: title, showsDivider: showsDivider) {
            Text(value)
                .font(AppTheme.Typography.mono(size: 16, weight: .medium))
                .monospacedDigit()
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .multilineTextAlignment(.trailing)
                .accessibilityIdentifier(accessibilityID ?? "")
        }
    }
}

/// Deep green studio behind the watch. Same in Light and Dark.
private struct WatchDetailStage: View {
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
