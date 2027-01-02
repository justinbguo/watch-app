import SwiftUI

/// Collection detail. `WatchDetailPage` owns the layout; this view adds ownership facts.
struct WatchProfileView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    let watch: Watch

    @State private var showEdit = false
    @State private var showCost = false
    @State private var showReport = false
    @State private var showDeleteConfirm = false

    var body: some View {
        WatchDetailPage(
            brand: current.brand,
            model: current.model,
            reference: current.reference,
            valueCents: appState.latestValuation(for: current.id)?.estimatedValueCents,
            locksMarketPrices: appState.locksMarketPrices,
            onUnlockPrices: { appState.presentPaywall(.priceLock) },
            missingValueText: isPricing ? WatchValueCopy.looking : WatchValueCopy.none,
            points: { range in
                PortfolioAggregator.portfolioSeries(
                    watches: [current],
                    valuations: appState.valuations,
                    range: range
                )
            },
            change: { points in
                // Without a cost, the change comes from the chart range.
                guard current.costCents != nil else {
                    return WatchDetailChange(
                        cents: PortfolioChartFormatting.deltaCents(in: points, selected: nil),
                        tenthsOfPercent: PortfolioChartFormatting.deltaTenthsOfPercent(in: points, selected: nil)
                    )
                }
                return WatchDetailChange(
                    cents: PortfolioAggregator.gainLossCents(for: current, valuations: appState.valuations) ?? 0,
                    tenthsOfPercent: PortfolioAggregator.gainLossTenthsOfPercent(for: current, valuations: appState.valuations)
                )
            }
        ) {
            WatchArtworkView(
                watch: current,
                size: AppTheme.Layout.watchDetailHero,
                presentation: .hero
            )
        } actions: {
            BareHeaderIconButton(
                systemImage: "pencil",
                accessibilityID: "watch-edit",
                accessibilityLabel: "Edit watch",
                foreground: AppTheme.Color.textPrimary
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
        } content: {
            details
        }
        .alert("Delete this watch?", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) {
                try? appState.deleteWatch(id: current.id)
                dismiss()
            }
            .accessibilityIdentifier("watch-delete-confirm")
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the watch and its value history from this device.")
        }
        .customPopup(
            isPresented: $showEdit,
            style: .tray,
            accessibilityID: "edit-watch-popup",
            closeAccessibilityID: "edit-watch-popup-close",
            showsCloseButton: false
        ) {
            EditWatchSheet(watch: current)
        }
        .customPopup(
            isPresented: $showCost,
            style: .tray,
            accessibilityID: "cost-popup",
            closeAccessibilityID: "cost-popup-close",
            showsCloseButton: false
        ) {
            CostBasisTray(watch: current)
        }
        .priceReport(current.price?.ticket, isPresented: $showReport)
    }

    private var current: Watch {
        appState.watches.first(where: { $0.id == watch.id }) ?? watch
    }

    private var isPricing: Bool { current.price.map { appState.isPricing($0.ticket) } ?? false }

    private var details: some View {
        VStack(spacing: 0) {
            if let price = current.price {
                VStack(alignment: .leading, spacing: 0) {
                    PriceSourceLinks(sources: price.sources, pricedOn: price.pricedOn, hasOtherColors: price.hasOtherColors == true)
                    if !isPricing {
                        TextLinkButton(
                            title: PriceReportCopy.link(hasPrice: appState.latestValuation(for: current.id) != nil),
                            accessibilityID: "price-report-open"
                        ) { showReport = true }
                    }
                }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, AppTheme.Space.screenHorizontal)
                    .padding(.bottom, AppTheme.Space.sm)
            }
            WatchDetailRow(
                title: "Cost basis",
                value: current.costCents.map { CurrencyMath.formatUSD(cents: $0) } ?? "Add",
                usesMono: current.costCents != nil,
                accessibilityID: "watch-detail-cost"
            ) {
                showCost = true
            }
            WatchDetailRow(title: "Purchased", value: purchaseDateLabel, usesMono: true)
            WatchDetailRow(title: "Box", value: inclusionLabel(current.hasBox))
            WatchDetailRow(title: "Papers", value: inclusionLabel(current.hasPapers))
            if current.identificationConfidence != nil {
                WatchDetailRow(title: "Reference match", value: referenceMatchLabel)
            }
            WatchDetailRow(title: "Condition", value: current.condition ?? "—")
            WatchDetailRow(
                title: "Wears",
                value: "\(appState.wearLogs(for: current.id).count)",
                usesMono: true,
                showsDivider: current.personalNotes?.isEmpty == false,
                accessibilityID: "watch-detail-wears"
            )
            if let notes = current.personalNotes, !notes.isEmpty {
                WatchDetailRow(title: "Notes", value: notes, showsDivider: false)
            }
        }
    }

    private var purchaseDateLabel: String {
        guard let date = current.monthBought else { return "—" }
        return date.formatted(Date.FormatStyle().month(.abbreviated).day().year())
    }

    private func inclusionLabel(_ included: Bool?) -> String {
        switch included {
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
}
