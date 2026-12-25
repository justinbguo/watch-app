import SwiftUI

/// A watch on another collector's profile. It never shows a price, cost, or note.
struct CollectorWatchView: View {
    @EnvironmentObject private var appState: AppState
    let watch: CollectorWatch
    let ownerID: UUID
    let list: ProfileSection

    @State private var errorMessage: String?

    private var isMe: Bool { ownerID == appState.profile.id }
    private var wishlistWatch: WishlistWatch { WishlistWatch(collectorWatch: watch) }
    private var saved: WishlistItem? { wishlistWatch.savedItem(in: appState.wishlist) }

    var body: some View {
        WatchDetailPage(
            brand: watch.brand,
            model: watch.model,
            reference: watch.reference,
            valueCents: nil,
            points: { _ in [] },
            change: { points in
                WatchDetailChange(
                    cents: PortfolioChartFormatting.deltaCents(in: points, selected: nil),
                    tenthsOfPercent: PortfolioChartFormatting.deltaTenthsOfPercent(in: points, selected: nil)
                )
            }
        ) {
            WatchArtworkView(
                style: watch.artworkStyle,
                reference: watch.reference,
                slug: wishlistWatch.sample?.id,
                brand: watch.brand,
                model: watch.model,
                size: AppTheme.Layout.watchDetailHero,
                presentation: .hero
            )
        } actions: {
            if !isMe {
                WishlistHeartButton(
                    isSaved: saved != nil,
                    watchName: watch.title,
                    accessibilityID: "collector-watch-heart",
                    foreground: AppTheme.WatchStage.ink,
                    action: toggleSaved
                )
            }
        } content: {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                Text(ownerLine)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .padding(.horizontal, AppTheme.Space.md)
                    .accessibilityIdentifier("collector-watch-owner")
                if let errorMessage {
                    Text(errorMessage)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.negative)
                        .padding(.horizontal, AppTheme.Space.md)
                }
                if let sample = wishlistWatch.sample {
                    VStack(spacing: 0) {
                        WatchDetailRow(title: "Case size", value: sample.caseSize)
                        WatchDetailRow(title: "Movement", value: sample.movement, showsDivider: false)
                    }
                }
            }
        }
        .onAppear {
            appState.track("collector_watch_opened", properties: ["list": list.rawValue.lowercased()])
        }
    }

    private var ownerLine: String {
        let name = appState.collectorProfile(id: ownerID)?.collector.resolvedDisplayName ?? "This collector"
        let owner = isMe ? "your" : "\(name)\u{2019}s"
        return list == .wishlist ? "On \(owner) wishlist" : "In \(owner) collection"
    }

    private func toggleSaved() {
        errorMessage = nil
        do {
            if let saved {
                try appState.deleteWishlistItem(id: saved.id)
            } else {
                try appState.addWishlistItem(wishlistWatch.quickSaveDraft)
            }
        } catch {
            errorMessage = "Could not update your wishlist. Try again."
        }
    }
}
