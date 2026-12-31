import SwiftUI
import UIKit

struct CollectionView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.tabSelection) private var tabSelection
    @AppStorage(CollectionViewMode.storageKey) private var viewModeRaw = CollectionViewMode.default.rawValue
    @State private var showAddWatch = false
    @State private var addWatchStage: AddWatchStage = AddWatchFlow.initialStage
    @State private var showLogWear = false
    @State private var costWatch: Watch?
    @State private var path: [Watch] = []
    @State private var showSharePopup = false
    @State private var shareConfig = SharePosterConfig.make(watches: [CollectionShareWatch]())
    @State private var shareImage: UIImage?
    @State private var range: PortfolioRange = .oneYear
    @State private var sort: CollectionSort = .recentlyAdded
    @State private var scrubbedPoint: PortfolioPoint?

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    portfolioHeader
                    if isEmpty {
                        EmptyPortfolioChart().padding(.top, AppTheme.Space.sm)
                    } else {
                        PortfolioChartView(
                            points: chartPoints,
                            isNegative: PortfolioChartFormatting.isNegative(in: chartPoints, selected: scrubbedPoint),
                            selectedPoint: $scrubbedPoint
                        )
                        .allowsHitTesting(!appState.locksMarketPrices)
                        .padding(.top, AppTheme.Space.sm)
                    }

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
                    setupSection

                    controls
                        .padding(.horizontal, AppTheme.Space.md)
                        .padding(.top, AppTheme.Space.md)

                    if isEmpty {
                        EmptyCollectionGuide(onAdd: addWatch)
                    } else {
                        watchCollection
                    }
                }
                .padding(.bottom, AppTheme.Layout.tabBarClearance)
            }
            .scrollIndicators(.hidden)
            .contentMargins(.bottom, AppTheme.Space.sm, for: .scrollContent)
            .watchScreenBackground()
            .overlay(alignment: .top) {
                CollectionStatusBarMask()
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Watch.self) { watch in
                WatchProfileView(watch: watch)
            }
            .onAppear {
                Haptics.prepareSelection()
                revealCollectionIfReady()
            }
            .onChange(of: appState.watches.count) { _, _ in
                revealCollectionIfReady()
            }
            .onChange(of: showAddWatch) { _, showing in
                if !showing { revealCollectionIfReady() }
            }
            .onChange(of: range) { _, newValue in
                scrubbedPoint = nil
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
            item: $costWatch,
            style: .tray,
            accessibilityID: "cost-popup",
            closeAccessibilityID: "cost-popup-close",
            showsCloseButton: false
        ) { watch in
            CostBasisTray(watch: watch)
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
                locksValues: appState.locksMarketPrices,
                onShare: {
                    appState.track("share_tapped", properties: ["surface": "collection"])
                },
                onClose: {
                    showSharePopup = false
                }
            )
        }
        .background {
            if showsPopup {
                Color.clear.watchHidesTabBar()
            }
        }
    }

    private var isEmpty: Bool { appState.watches.isEmpty }

    private var showsPopup: Bool {
        showSharePopup || showAddWatch || showLogWear || costWatch != nil
    }

    @ViewBuilder
    private var logWearSection: some View {
        if let today = appState.todaysWear {
            LogWearTodayCard(
                watch: today.watch,
                entry: today.entry,
                photoData: today.entry.photoPath.flatMap { appState.photoData(for: $0) },
                accessibilityCaption: logWearCaption,
                // RootView presents the paywall over every tab.
                isCovered: showsPopup || appState.paywallPlacement != nil,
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

    @ViewBuilder
    private var setupSection: some View {
        // The empty list already asks for the first watch.
        if let checklist = appState.setupChecklist, let next = checklist.next,
           !(isEmpty && next.step == .addOwnedWatch) {
            SetupNextStepCard(
                checklist: checklist,
                next: next,
                onOpen: { openSetup(next.step) },
                onDismiss: {
                    withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.morph, reduceMotion: reduceMotion)) {
                        appState.dismissSetup()
                    }
                }
            )
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.sm)
        }
    }

    private func openSetup(_ step: SetupChecklist.Step) {
        appState.track("setup_step_opened", properties: ["step": step.rawValue])
        switch step {
        case .addOwnedWatch, .addSecondWatch:
            addWatch()
        case .saveWishlistWatch, .setTargetPrice:
            tabSelection?.select(.wishlist)
        case .addCost:
            costWatch = appState.watches.last { $0.costCents == nil } ?? appState.watches.last
        case .addBoxAndPapers:
            path = appState.watches.last.map { [$0] } ?? []
        case .logWear:
            openLogWear()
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
        appState.isDemoCollection
    }

    private var collectionShareWatches: [CollectionShareWatch] {
        CollectionShareSnapshot.watches(from: appState.watches, valuations: appState.valuations)
    }

    private var shareSnapshot: CollectionShareSnapshot {
        CollectionShareSnapshot.make(
            watches: appState.watches,
            valuations: appState.valuations,
            hidesValues: shareConfig.hidesValues || appState.locksMarketPrices,
            config: shareConfig
        )
    }

    private var portfolioHeader: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            HStack(alignment: .center, spacing: AppTheme.Space.xs) {
                if appState.lacksAnyValue {
                    Text(WatchValueCopy.none)
                        .font(AppTheme.Typography.title)
                        .tracking(AppTheme.Tracking.title)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .accessibilityIdentifier("portfolio-value")
                } else {
                    LockedPrice(
                        locked: appState.locksMarketPrices,
                        unlock: { appState.presentPaywall(.priceLock) },
                        lockSize: 13,
                        accessibilityID: "price-unlock"
                    ) {
                        MoneyText(
                            cents: displayedValueCents,
                            font: AppTheme.Typography.moneyLarge,
                            accessibilityName: appState.locksMarketPrices ? LockedPriceCopy.accessibilityLabel : nil
                        )
                            .tracking(AppTheme.Tracking.hero)
                            .accessibilityIdentifier("portfolio-value")
                    }
                }
                if showsDemoPill {
                    DemoPill()
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.xs) {
                if !appState.lacksAnyValue {
                    LockedPrice(locked: appState.locksMarketPrices, unlock: { appState.presentPaywall(.priceLock) }, showsLock: false) {
                        Text(PortfolioChartFormatting.deltaLine(cents: deltaCents, tenthsOfPercent: deltaTenths))
                            .font(AppTheme.Typography.mono(size: 13, weight: .medium))
                            .monospacedDigit()
                            .tracking(AppTheme.Tracking.numeric)
                            .foregroundStyle(deltaCents >= 0 ? AppTheme.Color.positive : AppTheme.Color.negative)
                            .accessibilityLabel(appState.locksMarketPrices ? LockedPriceCopy.accessibilityLabel : PortfolioChartFormatting.deltaLine(cents: deltaCents, tenthsOfPercent: deltaTenths))
                            .accessibilityIdentifier("portfolio-gain-loss")
                    }
                }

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
                .tourTarget(.addWatch)
                CollectionViewModeSwitcher(mode: viewModeBinding)
                BareHeaderIconButton(
                    systemImage: "square.and.arrow.up",
                    accessibilityID: "collection-share",
                    accessibilityLabel: "Share your collection",
                    action: openSharePopup
                )
                .disabled(isEmpty)
                .opacity(isEmpty ? 0.35 : 1)
            }
            // Lines the last glyph up with the prices below, not its 44 pt target.
            .padding(.trailing, -AppTheme.Space.sm)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var watchCollection: some View {
        Group {
            if let columns = viewMode.columnCount {
                watchGrid(columns: columns)
            } else {
                watchList
            }
        }
        .padding(.top, AppTheme.Space.sm)
        .animation(AppTheme.Motion.morph, value: viewMode)
        .animation(AppTheme.Motion.morph, value: visibleWatches.map(\.id))
    }

    private var watchList: some View {
        VStack(spacing: 0) {
            let visible = visibleWatches
            ForEach(Array(visible.enumerated()), id: \.element.id) { index, watch in
                ZStack(alignment: .topLeading) {
                    NavigationLink(value: watch) {
                        WatchListRow(
                            watch: watch,
                            valueCents: appState.latestValuation(for: watch.id)?.estimatedValueCents,
                            gainCents: appState.gainLoss(for: watch)?.cents,
                            tenthsOfPercent: appState.gainLoss(for: watch)?.tenthsOfPercent,
                            showsDivider: index < visible.count - 1,
                            locksPrices: appState.locksMarketPrices,
                            unlockPrices: { appState.presentPaywall(.priceLock) },
                            publishesAccessibilityID: false
                        )
                    }
                    .buttonStyle(.plain)
                    AccessibilityStageMarker(identifier: "watch-row-\(watch.brand ?? "watch")")
                }
            }
        }
    }

    private func watchGrid(columns: Int) -> some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: AppTheme.Space.xs, alignment: .top), count: columns),
            spacing: AppTheme.Space.xs
        ) {
            ForEach(visibleWatches) { watch in
                ZStack(alignment: .topLeading) {
                    NavigationLink(value: watch) {
                        CollectionWatchCard(
                            watch: watch,
                            valueCents: appState.latestValuation(for: watch.id)?.estimatedValueCents,
                            gainCents: appState.gainLoss(for: watch)?.cents,
                            tenthsOfPercent: appState.gainLoss(for: watch)?.tenthsOfPercent,
                            mode: viewMode,
                            locksPrices: appState.locksMarketPrices,
                            unlockPrices: { appState.presentPaywall(.priceLock) },
                            publishesAccessibilityID: false
                        )
                    }
                    .buttonStyle(TactileButtonStyle())
                    AccessibilityStageMarker(identifier: "watch-card-\(watch.brand ?? "watch")")
                }
            }
        }
        .padding(.horizontal, AppTheme.Space.md)
    }

    private func revealCollectionIfReady() {
        guard !showAddWatch else { return }
        appState.revealCollectionValueIfNeeded()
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
        if appState.locksMarketPrices {
            shareConfig.hidesValues = true
        }
        refreshShareImage()
        appState.track("collection_share_opened")
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion) ?? AppTheme.Motion.reveal) {
            showSharePopup = true
        }
    }

    private func refreshShareImage() {
        shareImage = CollectionShareRenderer.render(
            shareSnapshot,
            colorScheme: colorScheme,
            photo: { [appState] in appState.photoData(for: $0) }
        )
    }
}

/// Opaque strip over the status bar so scrolled prices never sit behind the clock.
private struct CollectionStatusBarMask: View {
    var body: some View {
        GeometryReader { proxy in
            AppTheme.Color.background
                .frame(height: proxy.safeAreaInsets.top)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
