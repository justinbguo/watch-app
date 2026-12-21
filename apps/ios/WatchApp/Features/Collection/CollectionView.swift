import SwiftUI

struct CollectionView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showAddWatch = false
    @State private var range: PortfolioRange = .oneYear
    @State private var sort: CollectionSort = .recentlyAdded
    @State private var query = ""
    @State private var scrubbedPoint: PortfolioPoint?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                TabScreenHeader(
                    title: "Collection",
                    accessibilityID: "tab-header-collection",
                    actionTitle: "Add",
                    actionSystemImage: "plus",
                    actionAccessibilityID: "collection-add",
                    actionAccessibilityLabel: "Add a watch",
                    action: addWatch
                )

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

                                RangeSelector(selection: $range)
                                    .padding(.horizontal, AppTheme.Space.md)
                                    .padding(.top, AppTheme.Space.sm)

                                Text("Sample data")
                                    .font(AppTheme.Typography.caption)
                                    .foregroundStyle(AppTheme.Color.textSecondary)
                                    .padding(.horizontal, AppTheme.Space.md)
                                    .padding(.top, AppTheme.Space.xs)
                                    .accessibilityLabel("Sample data")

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
            }
            .watchScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Watch.self) { watch in
                WatchProfileView(watch: watch)
            }
            .sheet(isPresented: $showAddWatch) {
                AddWatchSheet()
            }
            .onChange(of: range) { _, newValue in
                scrubbedPoint = nil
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

    private var portfolioHeader: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            MoneyText(cents: displayedValueCents, font: AppTheme.Typography.moneyLarge)
                .tracking(AppTheme.Tracking.hero)
                .accessibilityIdentifier("portfolio-value")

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
        .padding(.top, AppTheme.Space.xs)
    }

    private var scrubCaption: String {
        if let scrubbedPoint {
            return PortfolioChartFormatting.scrubDateLabel(scrubbedPoint.date)
        }
        return PortfolioChartFormatting.rangeLabel(for: range)
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            if appState.watches.count > 1 {
                TextField("Search collection", text: $query)
                    .font(AppTheme.Typography.body)
                    .padding(.horizontal, AppTheme.Space.sm)
                    .frame(minHeight: AppTheme.TapTarget.minimum)
                    .background(AppTheme.Color.surfaceSecondary)
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous))
                    .accessibilityIdentifier("collection-search")
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: AppTheme.Space.xs) {
                    ForEach(CollectionSort.allCases) { option in
                        Button {
                            Haptics.selection()
                            sort = option
                        } label: {
                            Text(option.rawValue)
                                .font(AppTheme.Typography.captionEmphasis)
                                .foregroundStyle(sort == option ? AppTheme.Color.textPrimary : AppTheme.Color.textSecondary)
                                .padding(.horizontal, AppTheme.Space.sm)
                                .frame(minHeight: AppTheme.TapTarget.minimum)
                                .background(sort == option ? AppTheme.Color.surface : Color.clear)
                                .clipShape(Capsule())
                                .overlay {
                                    if sort == option {
                                        Capsule()
                                            .stroke(AppTheme.Color.accent, lineWidth: 2)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier(option.accessibilityIdentifier)
                    }
                }
            }
            .accessibilityElement(children: .contain)
        }
    }

    private var watchList: some View {
        VStack(spacing: 0) {
            ForEach(Array(visibleWatches.enumerated()), id: \.element.id) { index, watch in
                NavigationLink(value: watch) {
                    watchRow(watch, showsDivider: index < visibleWatches.count - 1)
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

    private func watchRow(_ watch: Watch, showsDivider: Bool) -> some View {
        let value = appState.latestValuation(for: watch.id)?.estimatedValueCents ?? 0
        let gain = PortfolioAggregator.gainLossCents(for: watch, valuations: appState.valuations)
        let percent = PortfolioAggregator.gainLossTenthsOfPercent(for: watch, valuations: appState.valuations)
        let brandLine = WatchNameFormatting.displayBrand(brand: watch.brand, model: watch.model)
        let modelLine = WatchNameFormatting.displayModel(brand: watch.brand, model: watch.model)

        return VStack(spacing: 0) {
            HStack(alignment: .center, spacing: AppTheme.Space.md) {
                WatchArtworkView(watch: watch, size: 92, presentation: .plain)
                VStack(alignment: .leading, spacing: 3) {
                    Text(brandLine.isEmpty ? "Watch" : brandLine)
                        .font(AppTheme.Typography.headline)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(1)
                    Text(modelLine)
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let reference = watch.reference, !reference.isEmpty {
                        Text(reference)
                            .font(AppTheme.Typography.mono(size: 12, weight: .medium))
                            .monospacedDigit()
                            .tracking(AppTheme.Tracking.numeric)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
                .layoutPriority(1)
                Spacer(minLength: AppTheme.Space.xs)
                VStack(alignment: .trailing, spacing: 4) {
                    MoneyText(cents: value, font: AppTheme.Typography.moneyCaption)
                    Text(PortfolioChartFormatting.deltaLine(cents: gain, tenthsOfPercent: percent))
                        .font(AppTheme.Typography.mono(size: 12, weight: .medium))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(gain >= 0 ? AppTheme.Color.positive : AppTheme.Color.negative)
                }
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.md)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(watch.displayName)
            .accessibilityIdentifier("watch-row-\(watch.brand ?? "watch")")

            if showsDivider {
                HairlineDivider()
                    .padding(.leading, 92 + AppTheme.Space.md + AppTheme.Space.md)
            }
        }
    }

    private func addWatch() {
        if appState.canAddWatch {
            showAddWatch = true
        } else {
            appState.presentPaywall(.featureGate)
        }
    }
}
