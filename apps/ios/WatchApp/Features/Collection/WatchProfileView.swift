import SwiftUI

struct WatchProfileView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    let watch: Watch

    @State private var showEdit = false
    @State private var showDeleteConfirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                hero
                    .padding(.horizontal, AppTheme.Space.md)
                valuationSection
                    .padding(.horizontal, AppTheme.Space.md)
                detailsSection
                SecondaryButton(title: "Edit Watch", systemImage: "pencil", accessibilityID: "watch-edit") {
                    showEdit = true
                }
                .padding(.horizontal, AppTheme.Space.md)
                SecondaryButton(title: "Delete Watch", systemImage: "trash", accessibilityID: "watch-delete", isDestructive: true) {
                    showDeleteConfirm = true
                }
                .padding(.horizontal, AppTheme.Space.md)
            }
            .padding(.top, AppTheme.Space.sm)
            .padding(.bottom, AppTheme.Space.xl)
        }
        .scrollIndicators(.hidden)
        .watchScreenBackground()
        .watchHidesTabBar()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .background {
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
            WatchArtworkView(
                watch: current,
                size: AppTheme.Layout.watchDetailHero,
                presentation: .hero,
                photoData: current.photoPaths.first.flatMap { appState.photoData(for: $0) }
            )
            .frame(maxWidth: .infinity)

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
        }
    }

    private var valuationSection: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            if appState.latestValuation(for: current.id) != nil {
                SparklineView(values: appState.series(for: current.id).map(\.estimatedValueCents))
                    .frame(height: 72)
                    .accessibilityIdentifier("watch-valuation-chart")
                Text("Estimated market value")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textTertiary)
                    .accessibilityIdentifier("watch-detail-estimate-caption")
            }
        }
    }

    private var detailsSection: some View {
        GroupedSection(title: "Details") {
            detailRow("Cost basis", current.costCents.map { CurrencyMath.formatUSD(cents: $0) } ?? "—")
            if let cost = current.costCents, let value = appState.latestValuation(for: current.id)?.estimatedValueCents {
                detailRow("Gain / loss", CurrencyMath.formatSignedUSD(cents: CurrencyMath.gainLossCents(valueCents: value, costCents: cost)))
                if let percent = CurrencyMath.gainLossTenthsOfPercent(valueCents: value, costCents: cost) {
                    detailRow("Return", CurrencyMath.formatPercent(tenthsOfPercent: percent))
                }
            }
            detailRow("Purchased", purchaseDateLabel)
            detailRow("Box", boxLabel)
            detailRow("Papers", papersLabel)
            detailRow("Reference match", referenceMatchLabel)
            detailRow("Condition", current.condition ?? "—", showsDivider: current.personalNotes?.isEmpty == false)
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
        case true: return "Yes"
        case false: return "No"
        case nil: return "Unknown"
        }
    }

    private var papersLabel: String {
        switch current.hasPapers {
        case true: return "Yes"
        case false: return "No"
        case nil: return "Unknown"
        }
    }

    private var referenceMatchLabel: String {
        guard let confidence = current.identificationConfidence, confidence > 0 else {
            return "—"
        }
        return "\(Int((confidence * 100).rounded()))%"
    }

    private func detailRow(_ title: String, _ value: String, showsDivider: Bool = true) -> some View {
        GroupedRow(title: title, showsDivider: showsDivider) {
            Text(value)
                .font(AppTheme.Typography.mono(size: 16, weight: .medium))
                .monospacedDigit()
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .multilineTextAlignment(.trailing)
        }
    }
}
