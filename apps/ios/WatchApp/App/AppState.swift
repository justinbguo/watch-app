import Foundation
import Combine

@MainActor
final class AppState: ObservableObject {
    @Published var profile: Profile
    @Published var watches: [Watch]
    @Published var valuations: [WatchValuation]
    @Published var wishlist: [WishlistItem]
    @Published var feedPosts: [FeedPost]
    @Published var entitlement: Entitlement
    @Published var acceptedInviteCount: Int

    let service: SupabaseService

    init(service: SupabaseService) {
        self.service = service
        let snapshot = service.loadSnapshot()
        self.profile = snapshot.profile
        self.watches = snapshot.watches
        self.valuations = snapshot.valuations
        self.wishlist = snapshot.wishlist
        self.feedPosts = snapshot.feedPosts
        self.entitlement = snapshot.entitlement
        self.acceptedInviteCount = snapshot.acceptedInviteCount
    }

    var isFeedUnlocked: Bool {
        profile.feedUnlockedAt != nil || acceptedInviteCount >= 3
    }

    var collectionValue: Decimal {
        watches.reduce(0) { partial, watch in
            partial + (latestValuation(for: watch.id)?.estimatedValue ?? 0)
        }
    }

    var costBasis: Decimal {
        watches.reduce(0) { $0 + ($1.cost ?? 0) }
    }

    var profitAndLoss: Decimal {
        collectionValue - costBasis
    }

    func latestValuation(for watchID: UUID) -> WatchValuation? {
        valuations
            .filter { $0.watchID == watchID }
            .max(by: { $0.valuedAt < $1.valuedAt })
    }

    func addSampleWatch() {
        let watch = Watch.sampleDraft(ownerID: profile.id)
        watches.insert(watch, at: 0)
        valuations.append(
            WatchValuation(
                id: UUID(),
                watchID: watch.id,
                valuedAt: Date(),
                estimatedValue: 8450,
                currency: "USD",
                source: "sample",
                isSample: true,
                createdAt: Date()
            )
        )
        service.track(AnalyticsEvent(name: "watch_added", properties: ["source": "stub"]))
    }

    func addWishlistSample() {
        wishlist.insert(WishlistItem.sampleRecommendation(ownerID: profile.id), at: 0)
        service.track(AnalyticsEvent(name: "wishlist_added", properties: ["source": "stub"]))
    }
}
