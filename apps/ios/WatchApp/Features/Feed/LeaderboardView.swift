import Combine
import SwiftUI

/// The Leaderboard tab: collectors ranked by public collection value.
struct LeaderboardView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.isTabActive) private var isTabActive
    @Environment(\.tabSelection) private var tabSelection
    @StateObject private var router = SocialRouter()

    var body: some View {
        NavigationStack(path: $router.path) {
            VStack(spacing: 0) {
                TabScreenHeader(title: "Leaderboard", accessibilityID: "tab-header-leaderboard")
                ranking
            }
            .watchScreenBackground()
            .watchStatusBarMask()
            .toolbar(.hidden, for: .navigationBar)
            .socialDestinations()
            .background {
                if isTabActive && router.hasPopup {
                    Color.clear.watchHidesTabBar()
                }
            }
        }
        .socialPopups(router)
        // A rank tile on a profile opened from here returns to the ranking.
        .onReceive(tabSelection?.reselected.eraseToAnyPublisher() ?? Empty().eraseToAnyPublisher()) { tab in
            if tab == .leaderboard { router.path = [] }
        }
        .onChange(of: isTabActive) { _, active in
            if active { appState.track("leaderboard_opened") }
        }
    }

    private var ranking: some View {
        let entries = appState.leaderboard()
        return ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                LeaderboardRankCard(
                    entry: entries.first { $0.id == appState.profile.id },
                    total: entries.count,
                    isHidden: !appState.profile.showCollectionValue
                )
                .padding(.bottom, AppTheme.Space.xs)
                ForEach(entries) { entry in
                    LeaderboardCard(entry: entry, isMe: entry.id == appState.profile.id) {
                        router.open(.collector(entry.id))
                    }
                }
            }
            .padding(.horizontal, AppTheme.Space.screenHorizontal)
            .padding(.top, AppTheme.Space.sm)
            .padding(.bottom, AppTheme.Space.md)
        }
        .scrollIndicators(.hidden)
        .watchTabBarClearance()
    }
}

/// Your rank over the U.S. map. The art keeps its left side dark for this text.
private struct LeaderboardRankCard: View {
    let entry: LeaderboardEntry?
    let total: Int
    let isHidden: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            Text("Your rank in the U.S.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.WatchStage.ink.opacity(0.8))
            Text(entry.map { "#\($0.rank)" } ?? "Not ranked")
                .font(entry == nil ? AppTheme.Typography.title : AppTheme.Typography.inter(size: 44, weight: .medium, relativeTo: .largeTitle))
                .foregroundStyle(AppTheme.WatchStage.ink)
                .accessibilityIdentifier("leaderboard-my-rank")
            Text(detail)
                .font(AppTheme.Typography.feedMeta)
                .foregroundStyle(AppTheme.WatchStage.ink.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
                // Longer messages wrap before they reach the map.
                .frame(maxWidth: 150, alignment: .leading)
        }
        .padding(AppTheme.Space.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: 168)
        .background {
            Image("leaderboard-us-map")
                .resizable()
                .scaledToFill()
                .accessibilityHidden(true)
        }
        .background(AppTheme.WatchStage.mid)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
    }

    private var detail: String {
        if entry != nil { return "Out of \(total) collectors." }
        return isHidden
            ? "Turn on Show collection value in Edit Profile to join."
            : "Add a watch to your collection to join."
    }
}

private struct LeaderboardCard: View {
    @EnvironmentObject private var appState: AppState
    let entry: LeaderboardEntry
    let isMe: Bool
    var onOpen: () -> Void

    var body: some View {
        HStack(spacing: AppTheme.Space.sm) {
            Button {
                Haptics.lightImpact()
                onOpen()
            } label: {
                HStack(spacing: AppTheme.Space.sm) {
                    Text("\(entry.rank)")
                        .font(AppTheme.Typography.mono(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.Leaderboard.badgeInk(rank: entry.rank))
                        .frame(width: 28, height: 28)
                        .background(AppTheme.Leaderboard.badge(rank: entry.rank), in: Circle())
                    CollectorAvatar(name: entry.collector.resolvedDisplayName, collectorID: entry.id, size: 40)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(isMe ? "\(entry.collector.resolvedHandle) (you)" : entry.collector.resolvedHandle)
                            .font(AppTheme.Typography.inter(size: 15, weight: .semibold, relativeTo: .callout))
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .lineLimit(1)
                        HStack(spacing: 4) {
                            Image(systemName: "watch.analog")
                                .font(.system(size: 13, weight: .medium))
                            Text("\(entry.watchCount)")
                                .font(AppTheme.Typography.mono(size: 13, weight: .regular))
                        }
                        .foregroundStyle(AppTheme.Color.textSecondary)
                    }
                    Spacer(minLength: AppTheme.Space.xs)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(TactileButtonStyle())
            LockedPrice(locked: appState.locksMarketPrices, unlock: { appState.presentPaywall(.priceLock) }, lockSize: 10) {
                MoneyText(
                    cents: entry.collectionValueCents,
                    font: AppTheme.Typography.mono(size: 16, weight: .medium),
                    accessibilityName: appState.locksMarketPrices ? LockedPriceCopy.accessibilityLabel : nil
                )
                    .fixedSize()
            }
        }
        .padding(AppTheme.Space.sm)
        .background(
            AppTheme.Color.surface,
            in: RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            [
                "Rank \(entry.rank)",
                entry.collector.resolvedHandle,
                "\(entry.watchCount) \(entry.watchCount == 1 ? "watch" : "watches")",
                appState.locksMarketPrices ? LockedPriceCopy.accessibilityLabel : CurrencyMath.formatUSD(cents: entry.collectionValueCents)
            ].joined(separator: ", ")
        )
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "leaderboard-row-\(entry.collector.resolvedHandle)")
        }
    }
}
