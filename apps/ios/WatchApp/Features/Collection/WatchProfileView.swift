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
                wearSection
                    .padding(.horizontal, AppTheme.Space.md)
                PrimaryButton(title: "Edit Watch", accessibilityID: "watch-edit") {
                    showEdit = true
                }
                .padding(.horizontal, AppTheme.Space.md)
                SecondaryButton(title: "Delete Watch", accessibilityID: "watch-delete") {
                    showDeleteConfirm = true
                }
                .padding(.horizontal, AppTheme.Space.md)
            }
            .padding(.top, AppTheme.Space.md)
            .padding(.bottom, AppTheme.Space.xl)
        }
        .watchScreenBackground()
        .watchHidesTabBar()
        .navigationTitle("Watch")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .sheet(isPresented: $showEdit) {
            EditWatchSheet(watch: current)
        }
        .alert("Delete this watch?", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) {
                try? appState.deleteWatch(id: current.id)
                dismiss()
            }
            .accessibilityIdentifier("watch-delete-confirm")
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the watch, its sample valuations, and its wear log from this device.")
        }
    }

    private var current: Watch {
        appState.watches.first(where: { $0.id == watch.id }) ?? watch
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            WatchArtworkView(
                watch: current,
                size: 220,
                presentation: .hero,
                photoData: current.photoPaths.first.flatMap { appState.photoData(for: $0) }
            )
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                if let brand = current.brand, !brand.isEmpty {
                    Text(brand)
                        .font(AppTheme.Typography.headline)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                }
                Text(WatchNameFormatting.displayModel(brand: current.brand, model: current.model))
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityIdentifier("watch-detail-name")
                if let reference = current.reference, !reference.isEmpty {
                    Text(reference)
                        .font(AppTheme.Typography.mono(size: 16, weight: .medium))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                HStack(spacing: AppTheme.Space.xs) {
                    SpecBadge(title: "Box", isOn: current.hasBox)
                    SpecBadge(title: "Papers", isOn: current.hasPapers)
                    if let confidence = current.identificationConfidence, confidence > 0 {
                        ConfidenceBadge(confidence: confidence)
                    }
                }
            }
        }
    }

    private var valuationSection: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            HStack {
                Text("Value over time")
                    .font(AppTheme.Typography.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                Spacer()
                Text("Sample data")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
            if let value = appState.latestValuation(for: current.id) {
                MoneyText(cents: value.estimatedValueCents, font: AppTheme.Typography.moneyLarge)
                    .tracking(AppTheme.Tracking.hero)
                let gain = PortfolioAggregator.gainLossCents(for: current, valuations: appState.valuations)
                let percent = PortfolioAggregator.gainLossTenthsOfPercent(for: current, valuations: appState.valuations)
                Text(PortfolioChartFormatting.deltaLine(cents: gain, tenthsOfPercent: percent))
                    .font(AppTheme.Typography.mono(size: 13, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(gain >= 0 ? AppTheme.Color.positive : AppTheme.Color.negative)
                SparklineView(values: appState.series(for: current.id).map(\.estimatedValueCents))
                    .frame(height: 72)
                    .accessibilityIdentifier("watch-valuation-chart")
                Text("Estimate only. Not a guaranteed sale price.")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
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
            detailRow("Condition", current.condition ?? "—", showsDivider: current.personalNotes?.isEmpty == false)
            if let notes = current.personalNotes, !notes.isEmpty {
                detailRow("Notes", notes, showsDivider: false)
            }
        }
    }

    private var wearSection: some View {
        let logs = appState.wearLogs(for: current.id)
        return VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            HStack {
                Text("Wear log")
                    .font(AppTheme.Typography.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                Spacer()
                Text("\(logs.count)")
                    .font(AppTheme.Typography.mono(size: 17, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .accessibilityIdentifier("wear-count")
                    .accessibilityLabel("\(logs.count)")
            }
            PrimaryButton(title: "Log wear today", accessibilityID: "log-wear-today") {
                _ = try? appState.logWearToday(watchID: current.id)
            }
            if logs.isEmpty {
                Text("No wears logged yet.")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            } else {
                ForEach(logs.prefix(8)) { entry in
                    HStack {
                        Text(entry.wornOn, format: Date.FormatStyle().month(.abbreviated).day().year())
                            .font(AppTheme.Typography.body)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                        Spacer()
                        Text("Worn")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                    }
                    .padding(.vertical, AppTheme.Space.xs)
                    HairlineDivider()
                }
            }
        }
    }

    private var purchaseDateLabel: String {
        guard let date = current.monthBought else { return "—" }
        return date.formatted(Date.FormatStyle().month(.abbreviated).day().year())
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
