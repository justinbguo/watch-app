import SwiftUI

struct WishlistView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isTabActive) private var isTabActive
    @State private var selectedTab = WishlistDiscovery.forYouTab
    @State private var query = ""
    @State private var searchExpanded = false
    @State private var path: [WishlistWatch] = []
    @State private var toast: WishlistToast?
    @State private var toastTask: Task<Void, Never>?

    private let columns = [
        GridItem(.flexible(), spacing: AppTheme.Space.sm, alignment: .top),
        GridItem(.flexible(), spacing: AppTheme.Space.sm, alignment: .top)
    ]

    var body: some View {
        NavigationStack(path: $path) {
            ZStack(alignment: .bottom) {
                VStack(spacing: 0) {
                    header
                    if searchExpanded {
                        searchField
                            .padding(.horizontal, AppTheme.Space.screenHorizontal)
                            .padding(.bottom, AppTheme.Space.xs)
                    }
                    discoveryTabs
                    ScrollView {
                        discoveryContent
                            .padding(.horizontal, AppTheme.Space.screenHorizontal)
                            .padding(.top, AppTheme.Space.md)
                            .padding(.bottom, AppTheme.Space.md)
                    }
                    .scrollIndicators(.hidden)
                    .watchTabBarClearance()
                }

                if let toast {
                    WishlistToastView(toast: toast) {
                        handleToastAction(toast)
                    }
                    .id(toast.id)
                    .padding(.bottom, AppTheme.Layout.toastBottomInset)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .watchScreenBackground()
            .watchStatusBarMask()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: WishlistWatch.self) { watch in
                WishlistDetailView(watch: watch, saved: watch.savedItem(in: appState.wishlist))
            }
            .task(id: isTabActive) {
                if isTabActive { await appState.refreshServerWatches() }
            }
            .onChange(of: appState.wishlist.count) { _, _ in
                reconcileTabAfterSaveChange()
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: AppTheme.Space.sm) {
            Text("Wishlist")
                .font(AppTheme.Typography.title)
                .tracking(AppTheme.Tracking.title)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("tab-header-wishlist")

            Spacer(minLength: AppTheme.Space.sm)

            BareHeaderIconButton(
                systemImage: searchExpanded ? "xmark" : "magnifyingglass",
                accessibilityID: searchExpanded ? "wishlist-search-close" : "wishlist-search-button",
                accessibilityLabel: searchExpanded ? "Close search" : "Search watches"
            ) {
                withAnimation(AppTheme.Motion.morph) {
                    searchExpanded.toggle()
                    if !searchExpanded {
                        query = ""
                    }
                }
            }
        }
        .padding(.horizontal, AppTheme.Space.screenHorizontal)
        .padding(.top, AppTheme.Space.xs)
        .padding(.bottom, AppTheme.Space.xs)
    }

    private var searchField: some View {
        HStack(spacing: AppTheme.Space.xs) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppTheme.Color.textTertiary)
                .offset(ButtonGlyph.opticalOffset(for: "magnifyingglass"))
            TextField("Search watches or ref...", text: $query)
                .font(AppTheme.Typography.callout)
                .accessibilityIdentifier("wishlist-search")
        }
        .padding(.horizontal, AppTheme.Space.sm)
        .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.minimum)
        .watchSearchField()
    }

    private var discoveryTabs: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: AppTheme.Space.xs) {
                    ForEach(tabs, id: \.self) { tab in
                        MatteChalkTab(
                            title: WishlistDiscovery.tabTitle(tab, savedCount: appState.wishlist.count),
                            isSelected: selectedTab == tab,
                            accessibilityID: WishlistDiscovery.tabAccessibilityID(tab)
                        ) {
                            selectedTab = tab
                        }
                        .id(tab)
                    }
                }
                .padding(.horizontal, AppTheme.Space.screenHorizontal)
            }
            .scrollIndicators(.hidden)
            .frame(minHeight: AppTheme.TapTarget.minimum)
            .scrollClipDisabled()
            .onChange(of: selectedTab) { _, newValue in
                withAnimation(AppTheme.Motion.snappy) {
                    proxy.scrollTo(newValue, anchor: .center)
                }
            }
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "wishlist-discovery-tabs")
        }
        .animation(AppTheme.Motion.snappy, value: selectedTab)
    }

    @ViewBuilder
    private var discoveryContent: some View {
        if selectedTab == WishlistDiscovery.savedTab, query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            savedGrid
        } else if visibleWatches.isEmpty {
            Text("No watches match that search.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, AppTheme.Space.sm)
        } else if selectedTab == WishlistDiscovery.allTab, query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            groupedAllGrid
        } else {
            watchGrid(
                visibleWatches,
                omitBrand: WishlistDiscovery.omitsBrandPrefix(for: selectedTab)
            )
        }
    }

    private var savedGrid: some View {
        LazyVGrid(columns: columns, spacing: AppTheme.Space.sm) {
            ForEach(appState.wishlist) { item in
                let watch = WishlistWatch(item: item)
                WishlistCard(
                    watch: watch,
                    title: WatchNameFormatting.displayTitle(brand: item.brand, model: item.model),
                    priceText: item.estimatedPriceCents.map { CurrencyMath.formatUSD(cents: $0) } ?? "Set target",
                    locksPrices: appState.locksMarketPrices,
                    unlockPrices: { appState.presentPaywall(.priceLock) },
                    isSaved: true,
                    accessibilityID: "wishlist-row-\(item.brand ?? "watch")",
                    heartAccessibilityID: "wishlist-row-heart-\(item.brand ?? "watch")"
                ) {
                    toggleSaved(watch)
                }
            }
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "wishlist-saved-grid")
        }
    }

    private var groupedAllGrid: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
            ForEach(WishlistDiscovery.groupedByBrand(visibleWatches), id: \.brand) { group in
                VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                    Text(group.brand)
                        .font(AppTheme.Typography.title)
                        .tracking(AppTheme.Tracking.title)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .accessibilityIdentifier("wishlist-brand-\(group.brand.replacingOccurrences(of: " ", with: "-"))")
                    watchGrid(group.watches, omitBrand: false)
                }
            }
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "wishlist-all-grouped")
        }
    }

    private func watchGrid(_ watches: [SampleWatchReference], omitBrand: Bool) -> some View {
        LazyVGrid(columns: columns, spacing: AppTheme.Space.sm) {
            ForEach(watches) { sample in
                let watch = WishlistWatch(sample: sample)
                let saved = watch.savedItem(in: appState.wishlist)
                let price = saved?.estimatedPriceCents ?? sample.estimatedMarketValueCents
                WishlistCard(
                    watch: watch,
                    title: WatchNameFormatting.discoveryCardTitle(brand: sample.brand, model: sample.model, omitBrand: omitBrand),
                    priceText: price.map { CurrencyMath.formatUSD(cents: $0) } ?? WatchValueCopy.none,
                    locksPrices: price != nil && appState.locksMarketPrices,
                    unlockPrices: { appState.presentPaywall(.priceLock) },
                    isSaved: saved != nil,
                    accessibilityID: "wishlist-discover-\(sample.id)",
                    heartAccessibilityID: "wishlist-heart-\(sample.id)"
                ) {
                    toggleSaved(watch)
                }
            }
        }
    }

    private var tabs: [String] {
        WishlistDiscovery.tabs(savedCount: appState.wishlist.count)
    }

    private var favoriteBrand: String? {
        appState.onboarding.answers.resolvedFavoriteBrand
    }

    private var visibleWatches: [SampleWatchReference] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return WatchCatalog.search(trimmed)
        }
        return WishlistDiscovery.watches(
            for: selectedTab,
            favoriteBrand: favoriteBrand,
            query: query
        )
    }

    private func toggleSaved(_ watch: WishlistWatch) {
        do {
            if let saved = watch.savedItem(in: appState.wishlist) {
                try appState.deleteWishlistItem(id: saved.id)
                show(WishlistToast(kind: .removed, watch: watch, item: saved))
            } else {
                let item = try appState.addWishlistItem(watch.quickSaveDraft)
                show(WishlistToast(kind: .saved, watch: watch, item: item))
            }
        } catch {
            return
        }
    }

    private func handleToastAction(_ toast: WishlistToast) {
        dismissToast()
        switch toast.kind {
        case .saved:
            var watch = toast.watch
            watch.focusesTarget = true
            path.append(watch)
        case .removed:
            guard toast.watch.savedItem(in: appState.wishlist) == nil else { return }
            _ = try? appState.addWishlistItem(
                toast.watch.draft(targetCents: toast.item.estimatedPriceCents, notes: toast.item.notes)
            )
        }
    }

    private func show(_ next: WishlistToast) {
        toastTask?.cancel()
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion)) {
            toast = next
        }
        toastTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            dismissToast()
        }
    }

    private func dismissToast() {
        toastTask?.cancel()
        withAnimation(AppTheme.Motion.quick) {
            toast = nil
        }
    }

    private func reconcileTabAfterSaveChange() {
        if appState.wishlist.isEmpty, selectedTab == WishlistDiscovery.savedTab {
            selectedTab = WishlistDiscovery.forYouTab
        }
        if !tabs.contains(selectedTab) {
            selectedTab = WishlistDiscovery.forYouTab
        }
    }
}

/// Equal-height card. The watch opens its page; the heart saves or removes it.
struct WishlistCard: View {
    let watch: WishlistWatch
    var title: String
    var priceText: String
    var locksPrices: Bool = false
    var unlockPrices: (() -> Void)? = nil
    var isSaved: Bool
    var accessibilityID: String
    var heartAccessibilityID: String
    var onToggleSaved: () -> Void

    var body: some View {
        NavigationLink(value: watch) {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                StudioWatchTile(shape: .portrait) {
                    WatchArtworkView(
                        brand: watch.brand,
                        reference: watch.reference,
                        slug: watch.sample?.id,
                        isOwned: false,
                        picture: watch.sample?.picture,
                        size: AppTheme.Layout.wishlistDiscoverArtwork,
                        presentation: .studio
                    )
                }
                EditorialFloatingCaption(
                    title: title,
                    brand: title == WatchNameFormatting.displayModel(brand: watch.brand, model: watch.model) ? nil : watch.brand,
                    priceText: priceText,
                    locksPrices: locksPrices,
                    unlockPrices: unlockPrices
                )
            }
            .frame(maxWidth: .infinity, minHeight: AppTheme.Layout.wishlistDiscoverCardHeight, alignment: .topLeading)
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityLabel("\(watch.brand) \(watch.model), \(locksPrices ? LockedPriceCopy.accessibilityLabel : priceText)\(isSaved ? ", saved" : "")")
        .accessibilityIdentifier(accessibilityID)
        // A sibling of the link, so each keeps its own tap target.
        .overlay(alignment: .topTrailing) {
            WishlistHeartButton(
                isSaved: isSaved,
                watchName: "\(watch.brand) \(watch.model)",
                accessibilityID: heartAccessibilityID,
                action: onToggleSaved
            )
        }
    }
}

/// Bare heart: ink in Light, white in Dark, filled once saved.
struct WishlistHeartButton: View {
    var isSaved: Bool
    var watchName: String
    var accessibilityID: String
    var foreground: Color = AppTheme.Color.textPrimary
    var action: () -> Void

    var body: some View {
        BareHeaderIconButton(
            systemImage: isSaved ? "heart.fill" : "heart",
            accessibilityID: accessibilityID,
            accessibilityLabel: isSaved ? "Remove \(watchName) from Wishlist" : "Save \(watchName) to Wishlist",
            foreground: foreground,
            glyphSize: AppTheme.Layout.wishlistHeartGlyph,
            action: action
        )
        .accessibilityAddTraits(isSaved ? [.isSelected] : [])
    }
}

struct WishlistToast: Identifiable {
    enum Kind {
        case saved
        case removed
    }

    let id = UUID()
    var kind: Kind
    var watch: WishlistWatch
    /// The item as it was, so Undo restores its target price and notes.
    var item: WishlistItem

    var title: String { kind == .saved ? "Saved to Wishlist" : "Removed from Wishlist" }
    var actionTitle: String { kind == .saved ? "Set target" : "Undo" }
    var actionAccessibilityID: String { kind == .saved ? "wishlist-set-target" : "wishlist-undo-remove" }
}

/// Confirmation just above the tab bar: the watch, what happened, and one follow-up.
struct WishlistToastView: View {
    let toast: WishlistToast
    var onAction: () -> Void

    var body: some View {
        HStack(spacing: AppTheme.Space.sm) {
            WatchArtworkView(item: toast.item, size: AppTheme.Layout.toastArtwork, presentation: .plain)
            VStack(alignment: .leading, spacing: 2) {
                Text(toast.title)
                    .font(AppTheme.Typography.inter(size: 15, weight: .semibold, relativeTo: .subheadline))
                    .tracking(AppTheme.Tracking.tight)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                Text(toast.item.displayName)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                Haptics.lightImpact()
                onAction()
            } label: {
                HairlineGhostLabel(content: .text(toast.actionTitle), size: .compact)
                    .frame(minHeight: AppTheme.TapTarget.feedMessage)
            }
            .buttonStyle(HairlineGhostButtonStyle(shape: .capsule, expandsHitTarget: true))
            .accessibilityIdentifier(toast.actionAccessibilityID)
        }
        .padding(.horizontal, AppTheme.Space.sm)
        .padding(.vertical, AppTheme.Space.xs)
        .tactileCard()
        .padding(.horizontal, AppTheme.Space.screenHorizontal)
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "wishlist-toast")
        }
    }
}
