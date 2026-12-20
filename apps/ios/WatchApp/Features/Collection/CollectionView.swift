import SwiftUI

struct CollectionView: View {
    @EnvironmentObject private var appState: AppState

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
                    List {
                        Section {
                            portfolioHeader
                        }
                        Section("Watches") {
                            ForEach(appState.watches) { watch in
                                NavigationLink(value: watch) {
                                    watchRow(watch)
                                }
                            }
                        }
                    }
                    .navigationDestination(for: Watch.self) { watch in
                        WatchProfileView(watch: watch)
                    }
                }
            }
            .background(Tokens.Color.background)
            .navigationTitle("Collection")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add", action: addWatch)
                        .accessibilityLabel("Add a watch")
                }
            }
        }
    }

    private var portfolioHeader: some View {
        Card {
            VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                HStack {
                    Text("Portfolio value")
                        .font(Tokens.Typography.caption)
                        .foregroundStyle(Tokens.Color.textSecondary)
                    Spacer()
                    SampleDataBadge()
                }
                Text(CurrencyFormat.usd(appState.collectionValue))
                    .font(Tokens.Typography.largeTitle)
                Text("Cost \(CurrencyFormat.usd(appState.costBasis))  ·  P&L \(CurrencyFormat.usd(appState.profitAndLoss))")
                    .font(Tokens.Typography.callout)
                    .foregroundStyle(Tokens.Color.textSecondary)
                Text("Chart and timeframe filters land with live valuations.")
                    .font(Tokens.Typography.caption)
                    .foregroundStyle(Tokens.Color.textSecondary)
            }
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
    }

    private func watchRow(_ watch: Watch) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Space.xxs) {
            Text(watch.displayName.isEmpty ? "Untitled watch" : watch.displayName)
                .font(Tokens.Typography.headline)
            if let value = appState.latestValuation(for: watch.id) {
                Text(CurrencyFormat.usd(value.estimatedValue))
                    .font(Tokens.Typography.callout)
                    .foregroundStyle(Tokens.Color.textSecondary)
            }
        }
        .padding(.vertical, Tokens.Space.xxs)
    }

    private func addWatch() {
        appState.addSampleWatch()
    }
}
