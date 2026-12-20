import Foundation

struct AppSnapshot {
    var profile: Profile
    var watches: [Watch]
    var valuations: [WatchValuation]
    var wishlist: [WishlistItem]
    var feedPosts: [FeedPost]
    var entitlement: Entitlement
    var acceptedInviteCount: Int
}

/// Thin boundary around database, auth, and storage.
/// Swap the stub for a live Supabase client without rewriting feature views.
protocol SupabaseService: AnyObject {
    func loadSnapshot() -> AppSnapshot
    func track(_ event: AnalyticsEvent)
}

final class StubSupabaseService: SupabaseService {
    private let profile = Profile.stub

    func loadSnapshot() -> AppSnapshot {
        AppSnapshot(
            profile: profile,
            watches: [],
            valuations: [],
            wishlist: [],
            feedPosts: [],
            entitlement: .stub(userID: profile.id),
            acceptedInviteCount: 0
        )
    }

    func track(_ event: AnalyticsEvent) {
        #if DEBUG
        print("event \(event.name) \(event.properties)")
        #endif
    }
}
