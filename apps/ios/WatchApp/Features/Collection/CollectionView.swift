import SwiftUI

struct CollectionView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showAddWatch = false

    var body: some View {
        NavigationStack {
            Group {
                if appState.watches.isEmpty {
                    EmptyState(
                        title: "See what your collection is worth",
                        message: "Add a watch by photo to identify the model and start your portfolio.",
                        actionTitle: "Add a watch",
                        action: addWatch
                    )
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: Tokens.Space.md) {
                            portfolioHeader
                            ForEach(appState.watches) { watch in
                                NavigationLink(value: watch) {
                                    watchRow(watch)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(Tokens.Space.md)
                    }
                    .navigationDestination(for: Watch.self) { watch in
                        WatchProfileView(watch: watch)
                    }
                }
            }
            .watchScreenBackground()
            .navigationTitle("Collection")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add", action: addWatch)
                        .accessibilityLabel("Add a watch")
                }
            }
            .sheet(isPresented: $showAddWatch) {
                AddWatchSheet()
            }
        }
    }

    private var portfolioHeader: some View {
        Card {
            VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                HStack {
                    OverlineLabel(text: "Portfolio value")
                    Spacer()
                    SampleDataBadge()
                }
                MoneyText(cents: appState.collectionValueCents, font: Tokens.Typography.moneyLarge)
                    .accessibilityIdentifier("portfolio-value")
                HStack(spacing: Tokens.Space.md) {
                    labeledMoney("Cost", appState.costBasisCents)
                    labeledMoney("P&L", appState.profitAndLossCents, signed: true)
                }
                SparklineView(values: portfolioSeries)
                    .frame(height: 56)
                Text("Sample values. Chart uses placeholder market history.")
                    .font(Tokens.Typography.caption)
                    .foregroundStyle(Tokens.Color.textSecondary)
            }
        }
    }

    private var portfolioSeries: [Int] {
        let series = appState.watches.flatMap { appState.series(for: $0.id).map(\.estimatedValueCents) }
        if series.isEmpty { return [appState.collectionValueCents] }
        return appState.watches.first.map { appState.series(for: $0.id).map(\.estimatedValueCents) } ?? series
    }

    private func labeledMoney(_ title: String, _ cents: Int, signed: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(Tokens.Typography.caption)
                .foregroundStyle(Tokens.Color.textSecondary)
            MoneyText(cents: cents, font: Tokens.Typography.moneyCaption, signed: signed)
        }
    }

    private func watchRow(_ watch: Watch) -> some View {
        Card {
            HStack(spacing: Tokens.Space.md) {
                WatchArtworkView(style: watch.artworkStyle, size: 56)
                VStack(alignment: .leading, spacing: Tokens.Space.xxs) {
                    Text(watch.displayName)
                        .font(Tokens.Typography.headline)
                        .foregroundStyle(Tokens.Color.textPrimary)
                    if let reference = watch.reference, !reference.isEmpty {
                        Text(reference)
                            .font(Tokens.Typography.caption.monospaced())
                            .foregroundStyle(Tokens.Color.textSecondary)
                    }
                }
                Spacer()
                if let value = appState.latestValuation(for: watch.id) {
                    MoneyText(cents: value.estimatedValueCents, font: Tokens.Typography.moneyCaption)
                }
            }
        }
        .accessibilityIdentifier("watch-row-\(watch.brand ?? "watch")")
    }

    private func addWatch() {
        if appState.canAddWatch {
            showAddWatch = true
        } else {
            appState.presentPaywall(.featureGate)
        }
    }
}
