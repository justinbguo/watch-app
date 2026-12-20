import SwiftUI

struct CollectionView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showAddWatch = false
    @State private var range: PortfolioRange = .oneYear
    @State private var sort: CollectionSort = .recentlyAdded
    @State private var query = ""

    var body: some View {
        NavigationStack {
            Group {
                if appState.watches.isEmpty {
                    EmptyState(
                        title: "See what your collection is worth",
                        message: "Add a watch by photo to identify the model and start your portfolio.",
                        actionTitle: "Add a watch",
                        actionAccessibilityID: "collection-empty-add",
                        action: addWatch
                    )
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                            portfolioHeader
                            controls
                            ForEach(visibleWatches) { watch in
                                NavigationLink(value: watch) {
                                    watchCard(watch)
                                }
                                .buttonStyle(.plain)
                            }
                            if visibleWatches.isEmpty {
                                Text("No watches match that search.")
                                    .font(Tokens.Typography.callout)
                                    .foregroundStyle(Tokens.Color.textSecondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(Tokens.Space.md)
                        .padding(.bottom, Tokens.Space.md)
                    }
                    .watchTabBarClearance()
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
                        .accessibilityIdentifier("collection-add")
                }
            }
            .sheet(isPresented: $showAddWatch) {
                AddWatchSheet()
            }
            .onChange(of: range) { _, newValue in
                appState.track("collection_chart_range", properties: ["range": newValue.rawValue])
            }
            .onChange(of: sort) { _, newValue in
                appState.track("collection_sorted", properties: ["sort": newValue.rawValue])
            }
        }
    }

    private var visibleWatches: [Watch] {
        PortfolioAggregator.sortedWatches(
            appState.watches,
            valuations: appState.valuations,
            sort: sort,
            query: query
        )
    }

    private var chartPoints: [PortfolioPoint] {
        appState.portfolioSeries(range: range)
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
                HStack(alignment: .firstTextBaseline, spacing: Tokens.Space.sm) {
                    GainLossPill(
                        cents: appState.profitAndLossCents,
                        tenthsOfPercent: appState.profitAndLossTenthsOfPercent
                    )
                    .accessibilityIdentifier("portfolio-gain-loss")
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Cost")
                            .font(Tokens.Typography.caption)
                            .foregroundStyle(Tokens.Color.textSecondary)
                        MoneyText(cents: appState.costBasisCents, font: Tokens.Typography.moneyCaption)
                    }
                }
                RangeSelector(selection: $range)
                PortfolioChartView(points: chartPoints, height: 118)
                Text("Sample values. Chart uses placeholder market history.")
                    .font(Tokens.Typography.caption)
                    .foregroundStyle(Tokens.Color.textSecondary)
            }
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.sm) {
            if appState.watches.count > 1 {
                TextField("Search collection", text: $query)
                    .font(Tokens.Typography.body)
                    .padding(.horizontal, Tokens.Space.sm)
                    .frame(minHeight: Tokens.TapTarget.minimum)
                    .background(Tokens.Color.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                            .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
                    )
                    .accessibilityIdentifier("collection-search")
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Tokens.Space.xs) {
                    ForEach(CollectionSort.allCases) { option in
                        Button {
                            sort = option
                        } label: {
                            Text(option.rawValue)
                                .font(Tokens.Typography.caption.weight(.semibold))
                                .foregroundStyle(sort == option ? Tokens.Color.background : Tokens.Color.textPrimary)
                                .padding(.horizontal, Tokens.Space.sm)
                                .frame(minHeight: Tokens.TapTarget.minimum)
                                .background(sort == option ? Tokens.Color.textPrimary : Tokens.Color.surface)
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule()
                                        .stroke(Tokens.Color.stroke, lineWidth: sort == option ? 0 : Tokens.Stroke.hairline)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier(option.accessibilityIdentifier)
                    }
                }
            }
            .accessibilityElement(children: .contain)
        }
    }

    private func watchCard(_ watch: Watch) -> some View {
        let value = appState.latestValuation(for: watch.id)?.estimatedValueCents ?? 0
        let gain = PortfolioAggregator.gainLossCents(for: watch, valuations: appState.valuations)
        let percent = PortfolioAggregator.gainLossTenthsOfPercent(for: watch, valuations: appState.valuations)

        return Card {
            HStack(alignment: .top, spacing: Tokens.Space.md) {
                WatchArtworkView(style: watch.artworkStyle, size: 64)
                VStack(alignment: .leading, spacing: Tokens.Space.xxs) {
                    if let brand = watch.brand, !brand.isEmpty {
                        Text(brand.uppercased())
                            .font(Tokens.Typography.overline)
                            .tracking(1.2)
                            .foregroundStyle(Tokens.Color.textSecondary)
                    }
                    Text(watch.displayName)
                        .font(Tokens.Typography.headline)
                        .foregroundStyle(Tokens.Color.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let reference = watch.reference, !reference.isEmpty {
                        Text(reference)
                            .font(Tokens.Typography.caption.monospaced())
                            .foregroundStyle(Tokens.Color.textSecondary)
                    }
                    GainLossPill(cents: gain, tenthsOfPercent: percent)
                }
                Spacer(minLength: Tokens.Space.xs)
                MoneyText(cents: value, font: Tokens.Typography.moneyCaption)
            }
        }
        .accessibilityElement(children: .contain)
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
