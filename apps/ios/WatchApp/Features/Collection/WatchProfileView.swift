import SwiftUI
import UIKit

struct WatchProfileView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    let watch: Watch

    @State private var showEdit = false
    @State private var showDeleteConfirm = false
    @State private var scrubbedPoint: PortfolioPoint?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                BareHeaderIconButton(
                    systemImage: "chevron.left",
                    accessibilityID: "watch-detail-back",
                    accessibilityLabel: "Back"
                ) {
                    dismiss()
                }
                Spacer(minLength: 0)
                BareHeaderIconButton(
                    systemImage: "pencil",
                    accessibilityID: "watch-edit",
                    accessibilityLabel: "Edit watch"
                ) {
                    showEdit = true
                }
                BareHeaderIconButton(
                    systemImage: "trash",
                    accessibilityID: "watch-delete",
                    accessibilityLabel: "Remove from collection",
                    foreground: AppTheme.Color.negative
                ) {
                    showDeleteConfirm = true
                }
            }
            .padding(.horizontal, AppTheme.Space.xs)
            .padding(.top, AppTheme.Space.xs)

            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                    hero
                        .padding(.horizontal, AppTheme.Space.md)
                    detailsSection
                }
                .padding(.top, AppTheme.Space.sm)
                .padding(.bottom, AppTheme.Space.xl)
            }
            .scrollIndicators(.hidden)
        }
        .watchScreenBackground()
        .watchHidesTabBar()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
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

    private var hero: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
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
                if let value = appState.latestValuation(for: current.id) {
                    MoneyText(cents: value.estimatedValueCents, font: AppTheme.Typography.moneyLarge)
                        .tracking(AppTheme.Tracking.hero)
                        .accessibilityIdentifier("watch-detail-value")
                    let gain = PortfolioAggregator.gainLossCents(for: current, valuations: appState.valuations)
                    let percent = PortfolioAggregator.gainLossTenthsOfPercent(for: current, valuations: appState.valuations)
                    Text(PortfolioChartFormatting.deltaLine(cents: gain, tenthsOfPercent: percent))
                        .font(AppTheme.Typography.mono(size: 13, weight: .medium))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(gain >= 0 ? AppTheme.Color.positive : AppTheme.Color.negative)
                }
            }

            HStack(spacing: AppTheme.Space.md) {
                artwork
                if !chartPoints.isEmpty {
                    valueChart
                }
            }
            .frame(height: AppTheme.Layout.watchDetailHero)
        }
    }

    /// The overlay pins the column width. Collector photos scale to fill and
    /// would otherwise push into the chart.
    private var artwork: some View {
        Color.clear
            .overlay {
                WatchArtworkView(
                    watch: current,
                    size: AppTheme.Layout.watchDetailHero,
                    presentation: .hero,
                    photoData: current.photoPaths.first.flatMap { appState.photoData(for: $0) }
                )
            }
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
    }

    private var chartPoints: [PortfolioPoint] {
        appState.series(for: current.id).map {
            PortfolioPoint(date: $0.valuedAt, valueCents: $0.estimatedValueCents)
        }
    }

    private var valueChart: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            chartReadout
            PortfolioChartView(
                points: chartPoints,
                height: AppTheme.Layout.watchDetailChartHeight,
                selectedPoint: $scrubbedPoint,
                accessibilityID: "watch-valuation-chart",
                accessibilityLabel: "Watch value chart"
            )
        }
        .frame(maxWidth: .infinity)
    }

    /// Stays laid out while hidden so the chart does not jump when a scrub starts.
    @ViewBuilder
    private var chartReadout: some View {
        if let point = PortfolioChartFormatting.displayedPoint(in: chartPoints, selected: scrubbedPoint) {
            VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                Text(CurrencyMath.formatUSD(cents: point.valueCents))
                    .font(AppTheme.Typography.mono(size: 16, weight: .bold))
                    .foregroundStyle(AppTheme.Color.textPrimary)
                Text(PortfolioChartFormatting.scrubDateLabel(point.date))
                    .font(AppTheme.Typography.mono(size: 12, weight: .medium))
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
            .monospacedDigit()
            .tracking(AppTheme.Tracking.numeric)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .opacity(scrubbedPoint == nil ? 0 : 1)
            .accessibilityElement(children: .combine)
            .accessibilityHidden(scrubbedPoint == nil)
            .accessibilityIdentifier("watch-chart-selection")
        }
    }

    private var detailsSection: some View {
        GroupedSection(title: "Details") {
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
