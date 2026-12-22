import SwiftUI

struct WishlistView: View {
    @EnvironmentObject private var appState: AppState
    @State private var selectedTab = WishlistDiscovery.forYouTab
    @State private var query = ""
    @State private var searchExpanded = false
    @State private var showCustomAdd = false
    @State private var managedItem: WishlistItem?
    @State private var movingItem: WishlistItem?
    @State private var toastSample: SampleWatchReference?
    @State private var toastTask: Task<Void, Never>?

    private let columns = [
        GridItem(.flexible(), spacing: AppTheme.Space.sm),
        GridItem(.flexible(), spacing: AppTheme.Space.sm)
    ]

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                VStack(spacing: 0) {
                    header
                    if searchExpanded {
                        searchField
                            .padding(.horizontal, AppTheme.Space.md)
                            .padding(.bottom, AppTheme.Space.xs)
                    }
                    discoveryTabs
                    ScrollView {
                        discoveryContent
                            .padding(.horizontal, AppTheme.Space.md)
                            .padding(.top, AppTheme.Space.md)
                            .padding(.bottom, AppTheme.Space.md)
                    }
                    .scrollIndicators(.hidden)
                    .watchTabBarClearance()
                }

                if let toastSample {
                    WishlistSavedToast(watchName: toastSample.displayName) {
                        openSavedPopup(for: toastSample)
                    }
                    .padding(.bottom, AppTheme.Layout.tabBarClearance - AppTheme.Space.md)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .watchTabTopSafeArea()
            .watchScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .background {
                if showCustomAdd || managedItem != nil || movingItem != nil {
                    Color.clear.watchHidesTabBar()
                }
            }
            .customPopup(
                isPresented: $showCustomAdd,
                style: .fullCard,
                accessibilityID: "wishlist-add-popup",
                closeAccessibilityID: "wishlist-add-popup-close",
                showsCloseButton: false
            ) {
                AddWishlistSheet()
            }
            .customPopup(
                item: $managedItem,
                style: .card,
                accessibilityID: "wishlist-saved-popup",
                closeAccessibilityID: "wishlist-saved-popup-close"
            ) { item in
                WishlistSavedPopup(
                    item: item,
                    onMove: {
                        managedItem = nil
                        movingItem = item
                    },
                    onRemoved: {
                        managedItem = nil
                        reconcileTabAfterSaveChange()
                    }
                )
            }
            .customPopup(
                item: $movingItem,
                style: .fullCard,
                accessibilityID: "wishlist-move-popup",
                closeAccessibilityID: "wishlist-move-popup-close",
                showsCloseButton: false
            ) { item in
                MoveToCollectionSheet(item: item) {
                    movingItem = nil
                    reconcileTabAfterSaveChange()
                }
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

            if !appState.wishlist.isEmpty {
                Text("\(appState.wishlist.count)")
                    .font(AppTheme.Typography.mono(size: 15, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .accessibilityIdentifier("wishlist-saved-count")
                    .accessibilityLabel("\(appState.wishlist.count) saved")
            }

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

            BareHeaderIconButton(
                systemImage: "plus",
                accessibilityID: "wishlist-add",
                accessibilityLabel: "Add a custom watch"
            ) {
                showCustomAdd = true
            }
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.top, AppTheme.Space.xs)
        .padding(.bottom, AppTheme.Space.xs)
    }

    private var searchField: some View {
        HStack(spacing: AppTheme.Space.xs) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppTheme.Color.textTertiary)
                .offset(SoftEnamelGlyph.opticalOffset(for: "magnifyingglass"))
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
                        CompactFilterPill(
                            title: WishlistDiscovery.tabTitle(tab, savedCount: appState.wishlist.count),
                            isSelected: selectedTab == tab,
                            accessibilityID: WishlistDiscovery.tabAccessibilityID(tab)
                        ) {
                            selectedTab = tab
                        }
                        .id(tab)
                    }
                }
                .padding(.horizontal, AppTheme.Space.md)
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .onChange(of: selectedTab) { _, newValue in
                withAnimation(AppTheme.Motion.snappy) {
                    proxy.scrollTo(newValue, anchor: .center)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("wishlist-discovery-tabs")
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
            watchGrid(visibleWatches)
        }
    }

    private var savedGrid: some View {
        LazyVGrid(columns: columns, spacing: AppTheme.Space.sm) {
            ForEach(appState.wishlist) { item in
                WishlistSavedCard(item: item) {
                    Haptics.lightImpact()
                    managedItem = item
                }
            }
        }
        .accessibilityIdentifier("wishlist-saved-grid")
    }

    private var groupedAllGrid: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
            ForEach(WishlistDiscovery.groupedByBrand(visibleWatches), id: \.brand) { group in
                VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                    Text(group.brand)
                        .font(AppTheme.Typography.headline)
                        .tracking(AppTheme.Tracking.title)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .accessibilityIdentifier("wishlist-brand-\(group.brand.replacingOccurrences(of: " ", with: "-"))")
                    watchGrid(group.watches)
                }
            }
        }
        .accessibilityIdentifier("wishlist-all-grouped")
    }

    private func watchGrid(_ watches: [SampleWatchReference]) -> some View {
        LazyVGrid(columns: columns, spacing: AppTheme.Space.sm) {
            ForEach(watches) { sample in
                let saved = WishlistDiscovery.savedItem(matching: sample, in: appState.wishlist)
                WishlistDiscoverCard(
                    sample: sample,
                    isSaved: saved != nil,
                    valueCents: saved?.estimatedPriceCents ?? sample.estimatedMarketValueCents,
                    accessibilityID: "wishlist-discover-\(sample.id)"
                ) {
                    handleDiscoverTap(sample)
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
            return WishlistDiscovery.filtered(WatchCatalog.references, query: trimmed)
        }
        return WishlistDiscovery.watches(
            for: selectedTab,
            favoriteBrand: favoriteBrand,
            query: query
        )
    }

    private func handleDiscoverTap(_ sample: SampleWatchReference) {
        if let saved = WishlistDiscovery.savedItem(matching: sample, in: appState.wishlist) {
            Haptics.lightImpact()
            managedItem = saved
            return
        }

        do {
            _ = try appState.addWishlistItem(WishlistDiscovery.draft(from: sample))
            Haptics.lightImpact()
            showToast(for: sample)
        } catch {
            return
        }
    }

    private func openSavedPopup(for sample: SampleWatchReference) {
        toastTask?.cancel()
        toastSample = nil
        if let saved = WishlistDiscovery.savedItem(matching: sample, in: appState.wishlist) {
            managedItem = saved
        }
    }

    private func showToast(for sample: SampleWatchReference) {
        toastTask?.cancel()
        withAnimation(AppTheme.Motion.reveal) {
            toastSample = sample
        }
        toastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_200_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(AppTheme.Motion.quick) {
                toastSample = nil
            }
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

/// Bare header icon with a 44 pt hit target and no circular well.
struct BareHeaderIconButton: View {
    let systemImage: String
    var accessibilityID: String
    var accessibilityLabel: String
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.lightImpact()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(AppTheme.Color.textPrimary)
                .offset(SoftEnamelGlyph.opticalOffset(for: systemImage))
                .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(SoftEnamelTextButtonStyle())
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier(accessibilityID)
    }
}

/// Equal-height discovery card: transparent watch PNG, Brand + Model, mono value, heart state.
struct WishlistDiscoverCard: View {
    let sample: SampleWatchReference
    var isSaved: Bool
    var valueCents: Int
    var accessibilityID: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: AppTheme.Space.xs) {
                ZStack(alignment: .topTrailing) {
                    WatchArtworkView(
                        sample: sample,
                        size: AppTheme.Layout.wishlistDiscoverArtwork,
                        presentation: .plain
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: AppTheme.Layout.wishlistDiscoverArtwork)

                    Image(systemName: isSaved ? "heart.fill" : "heart")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(isSaved ? AppTheme.Color.accent : AppTheme.Color.textTertiary)
                        .offset(SoftEnamelGlyph.opticalOffset(for: isSaved ? "heart.fill" : "heart"))
                        .accessibilityHidden(true)
                }

                VStack(spacing: 2) {
                    Text(sample.brand)
                        .font(AppTheme.Typography.captionEmphasis)
                        .tracking(AppTheme.Tracking.tight)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .lineLimit(1)
                    Text(WatchNameFormatting.displayModel(brand: sample.brand, model: sample.model))
                        .font(AppTheme.Typography.watchRowTitle)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.78)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 36, alignment: .top)
                }

                Text(CurrencyMath.formatUSD(cents: valueCents))
                    .font(AppTheme.Typography.mono(size: 13, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(.horizontal, AppTheme.Space.xs)
            .padding(.vertical, AppTheme.Space.sm)
            .frame(maxWidth: .infinity, minHeight: AppTheme.Layout.wishlistDiscoverCardHeight, maxHeight: AppTheme.Layout.wishlistDiscoverCardHeight)
            .tactileCard(isSelected: isSaved)
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier(accessibilityID)
        .accessibilityAddTraits(isSaved ? [.isSelected] : [])
    }

    private var accessibilityLabel: String {
        let saved = isSaved ? ", saved" : ""
        return "\(sample.displayName), \(CurrencyMath.formatUSD(cents: valueCents))\(saved)"
    }
}

/// Saved wishlist card. Tapping opens the compact manage pop-up.
struct WishlistSavedCard: View {
    let item: WishlistItem
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: AppTheme.Space.xs) {
                ZStack(alignment: .topTrailing) {
                    WatchArtworkView(
                        item: item,
                        size: AppTheme.Layout.wishlistDiscoverArtwork,
                        presentation: .plain
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: AppTheme.Layout.wishlistDiscoverArtwork)

                    Image(systemName: "heart.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppTheme.Color.accent)
                        .offset(SoftEnamelGlyph.opticalOffset(for: "heart.fill"))
                        .accessibilityHidden(true)
                }

                VStack(spacing: 2) {
                    Text(WatchNameFormatting.displayBrand(brand: item.brand, model: item.model))
                        .font(AppTheme.Typography.captionEmphasis)
                        .tracking(AppTheme.Tracking.tight)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .lineLimit(1)
                    Text(WatchNameFormatting.displayModel(brand: item.brand, model: item.model))
                        .font(AppTheme.Typography.watchRowTitle)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.78)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 36, alignment: .top)
                }

                if let cents = item.estimatedPriceCents {
                    Text(CurrencyMath.formatUSD(cents: cents))
                        .font(AppTheme.Typography.mono(size: 13, weight: .medium))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else {
                    Text("Set target")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
            }
            .padding(.horizontal, AppTheme.Space.xs)
            .padding(.vertical, AppTheme.Space.sm)
            .frame(maxWidth: .infinity, minHeight: AppTheme.Layout.wishlistDiscoverCardHeight, maxHeight: AppTheme.Layout.wishlistDiscoverCardHeight)
            .tactileCard(isSelected: true)
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityLabel("\(item.displayName), saved")
        .accessibilityIdentifier("wishlist-row-\(item.brand ?? "watch")")
    }
}

/// Compact saved-watch actions: target price, Move to Collection, and remove.
struct WishlistSavedPopup: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.watchPresentedDismiss) private var presentedDismiss

    let item: WishlistItem
    var onMove: () -> Void
    var onRemoved: () -> Void

    @State private var targetPrice = ""
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                HStack(spacing: AppTheme.Space.md) {
                    WatchArtworkView(item: current, size: 72, presentation: .plain)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(WatchNameFormatting.displayTitle(brand: current.brand, model: current.model))
                            .font(AppTheme.Typography.headline)
                            .tracking(AppTheme.Tracking.headline)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                            .accessibilityIdentifier("wishlist-detail-name")
                        if let reference = current.reference, !reference.isEmpty {
                            Text(reference)
                                .font(AppTheme.Typography.watchRowReference)
                                .monospacedDigit()
                                .tracking(AppTheme.Tracking.numeric)
                                .foregroundStyle(AppTheme.Color.textSecondary)
                        }
                    }
                }

                LabeledField(
                    title: "Target price",
                    text: $targetPrice,
                    keyboard: .decimalPad,
                    accessibilityID: "wishlist-price"
                )

                if let errorMessage {
                    Text(errorMessage)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.negative)
                }

                PrimaryButton(
                    title: "Save target",
                    accessibilityID: "wishlist-target-save",
                    action: saveTarget
                )

                SecondaryButton(
                    title: "Move to Collection",
                    accessibilityID: "move-to-collection-\(current.brand ?? "watch")",
                    action: onMove
                )

                SecondaryButton(
                    title: "Remove",
                    systemImage: "trash",
                    accessibilityID: "wishlist-delete-\(current.brand ?? "watch")",
                    isDestructive: true,
                    action: remove
                )
            }
            .padding(.top, AppTheme.Space.xs)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .frame(maxHeight: 460)
        .onAppear(perform: populate)
    }

    private var current: WishlistItem {
        appState.wishlist.first(where: { $0.id == item.id }) ?? item
    }

    private func populate() {
        if let cents = current.estimatedPriceCents {
            targetPrice = String(cents / 100)
        }
    }

    private func saveTarget() {
        errorMessage = nil
        var updated = current
        updated.estimatedPriceCents = CurrencyMath.cents(fromDollarString: targetPrice)
        do {
            try appState.updateWishlistItem(updated)
            Haptics.success()
            presentedDismiss?()
        } catch {
            errorMessage = "Could not save this target price."
        }
    }

    private func remove() {
        do {
            try appState.deleteWishlistItem(id: current.id)
            Haptics.lightImpact()
            presentedDismiss?()
            onRemoved()
        } catch {
            errorMessage = "Could not remove this watch."
        }
    }
}

/// Instant save confirmation with an optional Set target action.
struct WishlistSavedToast: View {
    var watchName: String
    var onSetTarget: () -> Void

    var body: some View {
        HStack(spacing: AppTheme.Space.sm) {
            Image(systemName: "heart.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppTheme.Color.accent)
                .accessibilityHidden(true)
            Text("Saved \(watchName)")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: AppTheme.Space.xs)
            Button("Set target") {
                Haptics.lightImpact()
                onSetTarget()
            }
            .font(AppTheme.Typography.captionEmphasis)
            .foregroundStyle(AppTheme.Color.accent)
            .accessibilityIdentifier("wishlist-set-target")
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.sm)
        .tactileCard()
        .padding(.horizontal, AppTheme.Space.md)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("wishlist-toast")
    }
}
