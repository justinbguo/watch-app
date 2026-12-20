import Foundation

struct LocalStore: Codable {
    var profile: Profile
    var watches: [Watch]
    var valuations: [WatchValuation]
    var wishlist: [WishlistItem]
    var feedPosts: [FeedPost]
    var entitlementState: EntitlementState
    var inviteGate: InviteGateState
    var onboarding: OnboardingState
    var events: [AnalyticsEvent]

    static func fresh(now: Date = Date()) -> LocalStore {
        let profile = Profile(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            displayName: "Collector",
            avatarURL: nil,
            bio: nil,
            inviteCode: "watch01",
            onboardingWatchCount: nil,
            favoriteMakers: [],
            preferredPriceMinCents: nil,
            preferredPriceMaxCents: nil,
            preferredCaseWidthMm: nil,
            preferredColors: [],
            showCollectionValue: false,
            feedUnlockedAt: nil,
            createdAt: now,
            updatedAt: now
        )
        return LocalStore(
            profile: profile,
            watches: [],
            valuations: [],
            wishlist: [],
            feedPosts: [],
            entitlementState: .free(now: now),
            inviteGate: InviteGateState(inviteCode: profile.inviteCode),
            onboarding: .fresh,
            events: []
        )
    }
}

enum LocalStoreError: Error {
    case watchLimitReached
    case watchNotFound
}
