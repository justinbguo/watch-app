import SwiftUI
import UIKit

struct WatchProfileView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    let watch: Watch

    @State private var showEdit = false
    @State private var showDeleteConfirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Space.md) {
                hero
                valuationCard
                detailsCard
                wearCard
                PrimaryButton(title: "Edit Watch", accessibilityID: "watch-edit") {
                    showEdit = true
                }
                SecondaryButton(title: "Delete Watch", accessibilityID: "watch-delete") {
                    showDeleteConfirm = true
                }
            }
            .padding(Tokens.Space.md)
            .padding(.bottom, Tokens.Space.xl)
        }
        .watchScreenBackground()
        .navigationTitle("Watch")
        .navigationBarTitleDisplayMode(.inline)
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
        Card {
            VStack(alignment: .leading, spacing: Tokens.Space.md) {
                heroArtwork
                    .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                    if let brand = current.brand, !brand.isEmpty {
                        OverlineLabel(text: brand)
                    }
                    Text(current.model ?? current.displayName)
                        .font(Tokens.Typography.title)
                        .foregroundStyle(Tokens.Color.textPrimary)
                        .accessibilityIdentifier("watch-detail-name")
                    if let reference = current.reference, !reference.isEmpty {
                        Text(reference)
                            .font(Tokens.Typography.mono)
                            .foregroundStyle(Tokens.Color.textSecondary)
                    }
                    HStack(spacing: Tokens.Space.xs) {
                        SpecBadge(title: "Box", isOn: current.hasBox)
                        SpecBadge(title: "Papers", isOn: current.hasPapers)
                        if let confidence = current.identificationConfidence, confidence > 0 {
                            ConfidenceBadge(confidence: confidence)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var heroArtwork: some View {
        if let path = current.photoPaths.first, let data = appState.photoData(for: path), let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(height: 196)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous))
        } else {
            WatchArtworkView(style: current.artworkStyle, size: 148)
        }
    }

    private var valuationCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                HStack {
                    Text("Value over time")
                        .font(Tokens.Typography.headline)
                    Spacer()
                    SampleDataBadge()
                }
                if let value = appState.latestValuation(for: current.id) {
                    MoneyText(cents: value.estimatedValueCents, font: Tokens.Typography.moneyLarge)
                    let gain = PortfolioAggregator.gainLossCents(for: current, valuations: appState.valuations)
                    let percent = PortfolioAggregator.gainLossTenthsOfPercent(for: current, valuations: appState.valuations)
                    GainLossPill(cents: gain, tenthsOfPercent: percent)
                    SparklineView(values: appState.series(for: current.id).map(\.estimatedValueCents))
                        .frame(height: 72)
                        .accessibilityIdentifier("watch-valuation-chart")
                    Text("Estimate only. Not a guaranteed sale price.")
                        .font(Tokens.Typography.caption)
                        .foregroundStyle(Tokens.Color.textSecondary)
                }
            }
        }
    }

    private var detailsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                labeled("Cost basis", current.costCents.map { CurrencyMath.formatUSD(cents: $0) } ?? "—")
                if let cost = current.costCents, let value = appState.latestValuation(for: current.id)?.estimatedValueCents {
                    labeled("Gain / loss", CurrencyMath.formatSignedUSD(cents: CurrencyMath.gainLossCents(valueCents: value, costCents: cost)))
                    if let percent = CurrencyMath.gainLossTenthsOfPercent(valueCents: value, costCents: cost) {
                        labeled("Return", CurrencyMath.formatPercent(tenthsOfPercent: percent))
                    }
                }
                labeled("Purchased", purchaseDateLabel)
                labeled("Condition", current.condition ?? "—")
                if let notes = current.personalNotes, !notes.isEmpty {
                    labeled("Notes", notes)
                }
            }
        }
    }

    private var wearCard: some View {
        let logs = appState.wearLogs(for: current.id)
        return Card {
            VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                HStack {
                    Text("Wear log")
                        .font(Tokens.Typography.headline)
                    Spacer()
                    Text("\(logs.count)")
                        .font(Tokens.Typography.headline.monospacedDigit())
                        .accessibilityIdentifier("wear-count")
                        .accessibilityLabel("\(logs.count)")
                }
                PrimaryButton(title: "Log wear today", accessibilityID: "log-wear-today") {
                    _ = try? appState.logWearToday(watchID: current.id)
                }
                if logs.isEmpty {
                    Text("No wears logged yet.")
                        .font(Tokens.Typography.caption)
                        .foregroundStyle(Tokens.Color.textSecondary)
                } else {
                    ForEach(logs.prefix(8)) { entry in
                        HStack {
                            Text(entry.wornOn, format: Date.FormatStyle().month(.abbreviated).day().year())
                                .font(Tokens.Typography.body)
                            Spacer()
                            Text("Worn")
                                .font(Tokens.Typography.caption)
                                .foregroundStyle(Tokens.Color.textSecondary)
                        }
                    }
                }
            }
        }
    }

    private var purchaseDateLabel: String {
        guard let date = current.monthBought else { return "—" }
        return date.formatted(Date.FormatStyle().month(.abbreviated).day().year())
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .foregroundStyle(Tokens.Color.textSecondary)
            Spacer()
            Text(value)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
        .font(Tokens.Typography.body)
    }
}
