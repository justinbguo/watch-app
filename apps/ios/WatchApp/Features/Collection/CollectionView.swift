import SwiftUI

struct CollectionView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showAddWatch = false
    @State private var range: PortfolioRange = .oneYear
    @State private var sort: CollectionSort = .recentlyAdded
    @State private var query = ""
    @State private var searchExpanded = false
    @State private var scrubbedPoint: PortfolioPoint?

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
                    .watchTabBarClearance()
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            portfolioHeader
                            PortfolioChartView(
                                points: chartPoints,
                                isNegative: PortfolioChartFormatting.isNegative(in: chartPoints, selected: scrubbedPoint),
                                selectedPoint: $scrubbedPoint
                            )
                            .padding(.top, AppTheme.Space.sm)

                            PillSelectorRow(
                                options: Array(PortfolioRange.allCases),
                                selection: $range,
                                title: { $0.rawValue },
                                accessibilityID: { $0.accessibilityIdentifier },
                                fillsWidth: true
                            )
                            .padding(.horizontal, AppTheme.Space.md)
                            .padding(.top, AppTheme.Space.sm)

                            AddWatchActionBar(action: addWatch)
                                .padding(.horizontal, AppTheme.Space.md)
                                .padding(.top, AppTheme.Space.md)

                            controls
                                .padding(.horizontal, AppTheme.Space.md)
                                .padding(.top, AppTheme.Space.md)

                            watchList
                        }
                        .padding(.bottom, AppTheme.Layout.tabBarClearance)
                    }
                    .contentMargins(.bottom, AppTheme.Space.sm, for: .scrollContent)
                }
            }
            .watchScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Watch.self) { watch in
                WatchProfileView(watch: watch)
            }
            .sheet(isPresented: $showAddWatch) {
                AddWatchSheet()
            }
            .onAppear {
                Haptics.prepareSelection()
            }
            .onChange(of: range) { _, newValue in
                scrubbedPoint = nil
                appState.track("collection_chart_range", properties: ["range": newValue.rawValue])
            }
            .onChange(of: sort) { _, newValue in
                appState.track("collection_sorted", properties: ["sort": newValue.rawValue])
            }
            .accessibilityIdentifier("collection-root")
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

    private var displayedValueCents: Int {
        PortfolioChartFormatting.displayedValueCents(
            in: chartPoints,
            selected: scrubbedPoint,
            fallbackCents: appState.collectionValueCents
        )
    }

    private var deltaCents: Int {
        PortfolioChartFormatting.deltaCents(in: chartPoints, selected: scrubbedPoint)
    }

    private var deltaTenths: Int? {
        PortfolioChartFormatting.deltaTenthsOfPercent(in: chartPoints, selected: scrubbedPoint)
    }

    private var showsDemoPill: Bool {
        guard appState.onboarding.usedDemoCollection, !appState.watches.isEmpty else { return false }
        let demoKeys: Set<String> = [
            demoKey(SampleWatchCatalog.rolexSubmariner),
            demoKey(SampleWatchCatalog.omegaSpeedmaster),
            demoKey(SampleWatchCatalog.tudorBlackBay58)
        ]
        return appState.watches.allSatisfy { demoKeys.contains(demoKey($0)) }
    }

    private var portfolioHeader: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            HStack(alignment: .center, spacing: AppTheme.Space.xs) {
                MoneyText(cents: displayedValueCents, font: AppTheme.Typography.moneyLarge)
                    .tracking(AppTheme.Tracking.hero)
                    .accessibilityIdentifier("portfolio-value")
                if showsDemoPill {
                    DemoPill()
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.xs) {
                Text(PortfolioChartFormatting.deltaLine(cents: deltaCents, tenthsOfPercent: deltaTenths))
                    .font(AppTheme.Typography.mono(size: 13, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(deltaCents >= 0 ? AppTheme.Color.positive : AppTheme.Color.negative)
                    .accessibilityIdentifier("portfolio-gain-loss")

                Text(scrubCaption)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .accessibilityIdentifier(scrubbedPoint == nil ? "portfolio-range-label" : "portfolio-chart-selection")
            }
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.top, AppTheme.Space.sm)
    }

    private var scrubCaption: String {
        if let scrubbedPoint {
            return PortfolioChartFormatting.scrubDateLabel(scrubbedPoint.date)
        }
        return PortfolioChartFormatting.rangeLabel(for: range)
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            HStack(spacing: AppTheme.Space.xs) {
                if searchExpanded {
                    HStack(spacing: AppTheme.Space.xs) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppTheme.Color.textTertiary)
                        TextField("Search collection", text: $query)
                            .font(AppTheme.Typography.callout)
                            .accessibilityIdentifier("collection-search")
                        Button {
                            Haptics.lightImpact()
                            query = ""
                            searchExpanded = false
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AppTheme.Color.textSecondary)
                                .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                        }
                        .accessibilityLabel("Close search")
                        .accessibilityIdentifier("collection-search-close")
                    }
                    .padding(.leading, AppTheme.Space.sm)
                    .frame(minHeight: AppTheme.TapTarget.minimum)
                    .background(AppTheme.Color.surfaceSecondary)
                    .clipShape(Capsule())
                } else {
                    PillSelectorRow(
                        options: Array(CollectionSort.allCases),
                        selection: $sort,
                        title: { $0.rawValue },
                        accessibilityID: { $0.accessibilityIdentifier }
                    )

                    if appState.watches.count > 1 {
                        Button {
                            Haptics.lightImpact()
                            searchExpanded = true
                        } label: {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(AppTheme.Color.textPrimary)
                                .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                                .background(AppTheme.Color.surfaceSecondary)
                                .clipShape(Circle())
                        }
                        .buttonStyle(TactileButtonStyle())
                        .accessibilityLabel("Search collection")
                        .accessibilityIdentifier("collection-search-button")
                    }
                }
            }
        }
    }

    private var watchList: some View {
        VStack(spacing: 0) {
            ForEach(Array(visibleWatches.enumerated()), id: \.element.id) { index, watch in
                NavigationLink(value: watch) {
                    WatchListRow(
                        watch: watch,
                        valueCents: appState.latestValuation(for: watch.id)?.estimatedValueCents ?? 0,
                        gainCents: PortfolioAggregator.gainLossCents(for: watch, valuations: appState.valuations),
                        tenthsOfPercent: PortfolioAggregator.gainLossTenthsOfPercent(for: watch, valuations: appState.valuations),
                        showsDivider: index < visibleWatches.count - 1
                    )
                }
                .buttonStyle(.plain)
            }
            if visibleWatches.isEmpty {
                Text("No watches match that search.")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, AppTheme.Space.md)
                    .padding(.top, AppTheme.Space.md)
            }
        }
        .padding(.top, AppTheme.Space.sm)
    }

    private func addWatch() {
        if appState.canAddWatch {
            showAddWatch = true
        } else {
            appState.presentPaywall(.featureGate)
        }
    }

    private func demoKey(_ sample: SampleWatchReference) -> String {
        "\(sample.brand)|\(sample.model)|\(sample.referenceNumber)"
    }

    private func demoKey(_ watch: Watch) -> String {
        "\(watch.brand ?? "")|\(watch.model ?? "")|\(watch.reference ?? "")"
    }
}
