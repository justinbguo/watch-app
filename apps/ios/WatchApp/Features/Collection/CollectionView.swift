import SwiftUI
import UIKit

struct CollectionView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(CollectionViewMode.storageKey) private var viewModeRaw = CollectionViewMode.default.rawValue
    @State private var showAddWatch = false
    @State private var addWatchStage: AddWatchStage = AddWatchFlow.initialStage
    @State private var showLogWear = false
    @State private var showSharePopup = false
    @State private var shareConfig = SharePosterConfig.make(watches: [CollectionShareWatch]())
    @State private var shareImage: UIImage?
    @State private var range: PortfolioRange = .oneYear
    @State private var sort: CollectionSort = .recentlyAdded

    var body: some View {
        NavigationStack {
            Group {
                if appState.watches.isEmpty {
                    EmptyState(
                        title: "See what your collection is worth",
                        message: "Add a watch by photo to identify the model and start your portfolio.",
                        actionTitle: "Add a watch",
                        actionSystemImage: "plus",
                        actionAccessibilityID: "collection-empty-add",
                        action: addWatch
                    )
                    .watchTabBarClearance()
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            CollectionPortfolioChart(
                                points: appState.portfolioSeries(range: range),
                                range: range,
                                valueCents: appState.collectionValueCents,
                                showsDemoPill: appState.isDemoCollection
                            )

                            EditorialRailRow(
                                options: Array(PortfolioRange.allCases),
                                selection: $range,
                                title: { $0.rawValue },
                                accessibilityID: { $0.accessibilityIdentifier },
                                fillsWidth: true
                            )
                            .padding(.horizontal, AppTheme.Space.md)
                            .padding(.top, AppTheme.Space.sm)
                            .padding(.vertical, AppTheme.Space.xxs)

                            logWearSection

                            controls
                                .padding(.horizontal, AppTheme.Space.md)
                                .padding(.top, AppTheme.Space.md)

                            watchCollection(visibleWatches)
                        }
                        .padding(.bottom, AppTheme.Layout.tabBarClearance)
                    }
                    .scrollIndicators(.hidden)
                    .contentMargins(.bottom, AppTheme.Space.sm, for: .scrollContent)
                }
            }
            .watchScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Watch.self) { watch in
                WatchProfileView(watch: watch)
            }
            .onAppear {
                Haptics.prepareSelection()
            }
            .onChange(of: range) { _, newValue in
                appState.track("collection_chart_range", properties: ["range": newValue.rawValue])
            }
            .onChange(of: sort) { _, newValue in
                appState.track("collection_sorted", properties: ["sort": newValue.rawValue])
            }
            .onChange(of: viewModeRaw) { _, newValue in
                appState.track("collection_view_mode", properties: ["mode": newValue])
            }
            .onChange(of: shareConfig) { _, _ in
                refreshShareImage()
            }
            .background(alignment: .topLeading) {
                AccessibilityStageMarker(identifier: "collection-root")
            }
        }
        .customPopup(
            isPresented: $showAddWatch,
            style: AddWatchFlow.usesFullScreenChrome(for: addWatchStage) ? .fullScreen : .fullCard,
            accessibilityID: "add-watch-overlay",
            closeAccessibilityID: "add-watch-overlay-close",
            showsCloseButton: false,
            allowsBackdropDismiss: !AddWatchFlow.usesFullScreenChrome(for: addWatchStage),
            allowsDragDismiss: !AddWatchFlow.usesFullScreenChrome(for: addWatchStage)
        ) {
            AddWatchSheet(onStageChange: { addWatchStage = $0 })
        }
        .customPopup(
            isPresented: $showLogWear,
            style: .fullScreen,
            accessibilityID: "log-wear-popup",
            closeAccessibilityID: "log-wear-popup-close",
            showsCloseButton: false,
            allowsBackdropDismiss: false,
            allowsDragDismiss: false
        ) {
            LogWearSheet(watches: logWearWatches)
        }
        .customPopup(
            isPresented: $showSharePopup,
            style: .fullScreen,
            accessibilityID: "collection-share-popup",
            closeAccessibilityID: "collection-share-close",
            showsCloseButton: false,
            allowsBackdropDismiss: false,
            allowsDragDismiss: false
        ) {
            CollectionShareStudioView(
                collectionWatches: collectionShareWatches,
                config: $shareConfig,
                shareImage: shareImage,
                onShare: {
                    appState.track("share_tapped", properties: ["surface": "collection"])
                },
                onClose: {
                    showSharePopup = false
                }
            )
        }
        .background {
            if showSharePopup || showAddWatch || showLogWear {
                Color.clear.watchHidesTabBar()
            }
        }
    }

    @ViewBuilder
    private var logWearSection: some View {
        if let today = appState.todaysWear {
            LogWearTodayCard(
                watch: today.watch,
                entry: today.entry,
                photoData: today.entry.photoPath.flatMap { appState.photoData(for: $0) },
                accessibilityCaption: logWearCaption,
                action: openLogWear
            )
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.md)
        } else if let watch = appState.lastWear?.watch ?? logWearWatches.first {
            LogWearCard(watch: watch, caption: logWearCaption, action: openLogWear)
                .padding(.horizontal, AppTheme.Space.md)
                .padding(.top, AppTheme.Space.md)
        }
    }

    private var viewMode: CollectionViewMode {
        CollectionViewMode.resolved(from: viewModeRaw)
    }

    private var viewModeBinding: Binding<CollectionViewMode> {
        Binding(
            get: { viewMode },
            set: { newValue in
                withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.morph, reduceMotion: reduceMotion) ?? AppTheme.Motion.morph) {
                    viewModeRaw = newValue.rawValue
                }
            }
        )
    }

    private var visibleWatches: [Watch] {
        PortfolioAggregator.sortedWatches(
            appState.watches,
            valuations: appState.valuations,
            sort: sort,
            query: ""
        )
    }

    private var collectionShareWatches: [CollectionShareWatch] {
        CollectionShareSnapshot.watches(from: appState.watches, valuations: appState.valuations)
    }

    private var shareSnapshot: CollectionShareSnapshot {
        CollectionShareSnapshot.make(
            watches: appState.watches,
            valuations: appState.valuations,
            hidesValues: shareConfig.hidesValues,
            config: shareConfig
        )
    }

    private var controls: some View {
        HStack(spacing: AppTheme.Space.xs) {
            ScrollView(.horizontal) {
                HStack(spacing: AppTheme.Space.sm) {
                    ForEach(CollectionSort.allCases) { option in
                        EditorialRailTab(
                            title: option.title,
                            isSelected: sort == option,
                            accessibilityID: option.accessibilityIdentifier
                        ) {
                            sort = option
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(AppTheme.Motion.snappy, value: sort)

            HStack(spacing: 0) {
                BareHeaderIconButton(
                    systemImage: "plus",
                    accessibilityID: "collection-add",
                    accessibilityLabel: "Add a watch",
                    action: addWatch
                )
                CollectionViewModeSwitcher(mode: viewModeBinding)
                BareHeaderIconButton(
                    systemImage: "square.and.arrow.up",
                    accessibilityID: "collection-share",
                    accessibilityLabel: "Share your collection",
                    action: openSharePopup
                )
            }
            // Lines the last glyph up with the prices below, not its 44 pt target.
            .padding(.trailing, -AppTheme.Space.sm)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func watchCollection(_ watches: [Watch]) -> some View {
        Group {
            if let columns = viewMode.columnCount {
                watchGrid(watches, columns: columns)
            } else {
                watchList(watches)
            }
        }
        .padding(.top, AppTheme.Space.sm)
        .animation(AppTheme.Motion.morph, value: viewMode)
        .animation(AppTheme.Motion.morph, value: watches.map(\.id))
    }

    private func watchList(_ watches: [Watch]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(watches.enumerated()), id: \.element.id) { index, watch in
                NavigationLink(value: watch) {
                    WatchListRow(
                        watch: watch,
                        valueCents: appState.latestValuation(for: watch.id)?.estimatedValueCents ?? 0,
                        gainCents: PortfolioAggregator.gainLossCents(for: watch, valuations: appState.valuations),
                        tenthsOfPercent: PortfolioAggregator.gainLossTenthsOfPercent(for: watch, valuations: appState.valuations),
                        showsDivider: index < watches.count - 1
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func watchGrid(_ watches: [Watch], columns: Int) -> some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: AppTheme.Space.xs, alignment: .top), count: columns),
            spacing: AppTheme.Space.xs
        ) {
            ForEach(watches) { watch in
                NavigationLink(value: watch) {
                    CollectionWatchCard(
                        watch: watch,
                        valueCents: appState.latestValuation(for: watch.id)?.estimatedValueCents ?? 0,
                        gainCents: PortfolioAggregator.gainLossCents(for: watch, valuations: appState.valuations),
                        tenthsOfPercent: PortfolioAggregator.gainLossTenthsOfPercent(for: watch, valuations: appState.valuations),
                        mode: viewMode
                    )
                }
                .buttonStyle(TactileButtonStyle())
            }
        }
        .padding(.horizontal, AppTheme.Space.md)
    }

    private func addWatch() {
        if appState.canAddWatch {
            addWatchStage = AddWatchFlow.initialStage
            showAddWatch = true
        } else {
            appState.presentPaywall(.featureGate)
        }
    }

    private var logWearWatches: [Watch] {
        PortfolioAggregator.sortedWatches(
            appState.watches,
            valuations: appState.valuations,
            sort: .recentlyAdded,
            query: ""
        )
    }

    private var logWearCaption: String {
        guard let lastWear = appState.lastWear else { return "Log your first wear" }
        let model = WatchNameFormatting.displayModel(brand: lastWear.watch.brand, model: lastWear.watch.model)
        return Calendar.current.isDateInToday(lastWear.wornOn) ? "Today: \(model)" : "Last worn: \(model)"
    }

    private func openLogWear() {
        appState.track("wear_log_opened")
        showLogWear = true
    }

    private func openSharePopup() {
        shareConfig = SharePosterConfig.make(watches: collectionShareWatches)
        refreshShareImage()
        appState.track("collection_share_opened")
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion) ?? AppTheme.Motion.reveal) {
            showSharePopup = true
        }
    }

    private func refreshShareImage() {
        shareImage = CollectionShareRenderer.render(shareSnapshot, colorScheme: colorScheme)
    }
}

/// Value, gain, and chart. Owns the scrub state, so a finger on the chart
/// redraws this view and not the watch list.
private struct CollectionPortfolioChart: View {
    let points: [PortfolioPoint]
    let range: PortfolioRange
    let valueCents: Int
    let showsDemoPill: Bool

    @State private var scrubbedPoint: PortfolioPoint?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            PortfolioChartView(
                points: points,
                isNegative: deltaCents < 0,
                selectedPoint: $scrubbedPoint
            )
            .padding(.top, AppTheme.Space.sm)
        }
        .onChange(of: range) { _, _ in
            scrubbedPoint = nil
        }
    }

    private var displayedValueCents: Int {
        PortfolioChartFormatting.displayedValueCents(in: points, selected: scrubbedPoint, fallbackCents: valueCents)
    }

    private var deltaCents: Int {
        PortfolioChartFormatting.deltaCents(in: points, selected: scrubbedPoint)
    }

    private var deltaTenths: Int? {
        PortfolioChartFormatting.deltaTenthsOfPercent(in: points, selected: scrubbedPoint)
    }

    private var header: some View {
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
        .padding(.top, AppTheme.Space.md)
    }

    private var scrubCaption: String {
        if let scrubbedPoint {
            return PortfolioChartFormatting.scrubDateLabel(scrubbedPoint.date)
        }
        return PortfolioChartFormatting.rangeLabel(for: range)
    }
}
