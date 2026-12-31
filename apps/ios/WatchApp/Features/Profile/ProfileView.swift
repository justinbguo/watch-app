import SwiftUI

/// Your own profile. Only this screen shows the price of each watch.
struct ProfileView: View {
    @EnvironmentObject private var appState: AppState
    @StateObject private var router = SocialRouter()
    @State private var section: ProfileSection = .collection

    var body: some View {
        NavigationStack(path: $router.path) {
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                    header
                    SecondaryButton(title: "Edit Profile", systemImage: "pencil", accessibilityID: "profile-edit") {
                        router.profileSheet = .editProfile
                    }
                    EditorialRailRow(
                        options: ProfileSection.allCases,
                        selection: $section,
                        title: \.rawValue,
                        accessibilityID: { "profile-tab-\($0.rawValue.lowercased())" }
                    )
                    switch section {
                    case .collection: collection
                    case .wishlist: wishlist
                    case .posts: posts
                    }
                }
                .padding(.horizontal, AppTheme.Space.md)
                .padding(.top, AppTheme.Space.sm)
                .padding(.bottom, AppTheme.Layout.tabBarClearance)
            }
            .scrollIndicators(.hidden)
            .watchScreenBackground()
            .watchStatusBarMask()
            .toolbar(.hidden, for: .navigationBar)
            .socialDestinations()
            .background {
                if router.hasPopup {
                    Color.clear.watchHidesTabBar()
                }
            }
        }
        .socialPopups(router)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            VStack(alignment: .trailing, spacing: 0) {
                BareHeaderIconButton(
                    systemImage: "gearshape",
                    accessibilityID: "profile-settings",
                    accessibilityLabel: "Settings",
                    glyphSize: 20
                ) {
                    router.open(.settings)
                }
                CollectorIdentity(
                    collector: appState.currentCollector,
                    bio: appState.profile.bio,
                    nameAccessibilityID: "profile-display-name",
                    handleAccessibilityID: "profile-handle",
                    showsProBadge: appState.entitlementState.grantsPaidAccess
                ) {
                    LockedPrice(
                        locked: appState.locksMarketPrices,
                        unlock: { appState.presentPaywall(.priceLock) },
                        lockSize: 12,
                        accessibilityID: "price-unlock"
                    ) {
                        ProfileValue(
                            cents: appState.lacksAnyValue ? nil : appState.collectionValueCents,
                            isHidden: !appState.profile.showCollectionValue,
                            accessibilityID: "profile-stat-value",
                            accessibilityName: appState.locksMarketPrices ? LockedPriceCopy.accessibilityLabel : nil
                        )
                    }
                }
            }
            CollectorStats(
                collectorID: appState.profile.id,
                wearingToday: appState.todaysWear.map { CollectorWatch(watch: $0.watch) },
                idPrefix: "profile"
            )
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "tab-header-profile")
        }
    }

    @ViewBuilder
    private var collection: some View {
        if appState.watches.isEmpty {
            ProfileNote("Watches you add in Collection show up here.")
        } else {
            ProfileWatchGrid {
                ForEach(appState.watches) { watch in
                    tile(
                        title: WatchNameFormatting.displayTitle(brand: watch.brand, model: watch.model),
                        priceText: appState.latestValuation(for: watch.id)
                            .map { CurrencyMath.formatUSD(cents: $0.estimatedValueCents) } ?? WatchValueCopy.none,
                        locksPrices: appState.locksMarketPrices,
                        accessibilityID: "profile-watch",
                        route: .watch(watch)
                    ) {
                        WatchArtworkView(watch: watch, presentation: .studio)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var wishlist: some View {
        if appState.wishlist.isEmpty {
            ProfileNote("Watches you save in Wishlist show up here.")
        } else {
            ProfileWatchGrid {
                ForEach(appState.wishlist) { item in
                    tile(
                        title: WatchNameFormatting.displayTitle(brand: item.brand, model: item.model),
                        priceText: item.estimatedPriceCents.map { CurrencyMath.formatUSD(cents: $0) } ?? "No target",
                        locksPrices: appState.locksMarketPrices,
                        accessibilityID: "profile-wishlist-watch",
                        route: .wishlist(WishlistWatch(item: item))
                    ) {
                        WatchArtworkView(item: item, presentation: .studio)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var posts: some View {
        let mine = appState.feedPosts.filter { $0.authorID == appState.profile.id }
        if mine.isEmpty {
            ProfileNote("Post from the Feed, or share a wear, and it shows up here.")
        } else {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                ForEach(mine) { post in
                    CollectorPostRow(post: post, onOpen: { router.open(.post(post.id)) }) {
                        router.menu = SocialMenu(
                            target: ReportTarget(type: .post, id: post.id),
                            author: appState.currentCollector,
                            isMine: true
                        )
                    }
                }
            }
        }
    }

    private func tile<Artwork: View>(
        title: String,
        priceText: String,
        locksPrices: Bool = false,
        accessibilityID: String,
        route: SocialRoute,
        @ViewBuilder artwork: () -> Artwork
    ) -> some View {
        let artwork = artwork()
        return VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            Button {
                Haptics.lightImpact()
                router.open(route)
            } label: {
                VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                    StudioWatchTile { artwork }
                    Text(title)
                        .font(AppTheme.Typography.editorialCardTitle)
                        .tracking(AppTheme.Tracking.tight)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(TactileButtonStyle())
            LockedPrice(locked: locksPrices, unlock: { appState.presentPaywall(.priceLock) }, lockSize: 10) {
                Text(priceText)
                    .font(priceText.contains(where: \.isNumber)
                        ? AppTheme.Typography.mono(size: 14, weight: .medium)
                        : AppTheme.Typography.inter(size: 14, weight: .regular, relativeTo: .footnote))
                    .monospacedDigit()
                    .tracking(priceText.contains(where: \.isNumber) ? AppTheme.Tracking.numeric : 0)
                    .foregroundStyle(AppTheme.Color.textPrimary.opacity(0.78))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityLabel(locksPrices ? "\(title), \(LockedPriceCopy.accessibilityLabel)" : "\(title), \(priceText)")
        .accessibilityIdentifier(accessibilityID)
    }
}
