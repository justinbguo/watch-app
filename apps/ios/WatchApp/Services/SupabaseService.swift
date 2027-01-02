import Foundation

struct AppSnapshot {
    var profile: Profile
    var watches: [Watch]
    var valuations: [WatchValuation]
    var wishlist: [WishlistItem]
    var wearLogs: [WearLogEntry]
    var feedPosts: [FeedPost]
    var entitlement: Entitlement
    var entitlementState: EntitlementState
    var inviteGate: InviteGateState
    var onboarding: OnboardingState
    var acceptedInviteCount: Int
    var events: [AnalyticsEvent]
    var referrals: [Referral]
    var reports: [ContentReport]
    var blockedUsers: [BlockedUser]
    var dailyWearReminderEnabled: Bool
    var preferences: CollectorPreferences
    var comments: [FeedComment]
    var notifications: [FeedNotification]
    var follows: [Follow]
}

/// Thin boundary around database, auth, and storage.
/// Swap the local store for a live Supabase client without rewriting feature views.
protocol SupabaseService: AnyObject {
    func loadSnapshot() -> AppSnapshot
    func track(_ event: AnalyticsEvent)
    func persistOnboarding(_ onboarding: OnboardingState, profile: Profile)
    func identifyWatch(sampleID: String) async -> WatchIdentificationResult
    func savePhoto(_ data: Data, watchID: UUID) throws -> String
    func addWatch(_ draft: WatchDraft) throws -> Watch
    func updateWatch(_ watch: Watch) throws
    func deleteWatch(id: UUID) throws
    func logWear(watchID: UUID, on date: Date, note: String?, photoData: Data?) throws -> WearLogEntry
    func addWishlistItem(_ draft: WishlistDraft) throws -> WishlistItem
    func updateWishlistItem(_ item: WishlistItem) throws
    func deleteWishlistItem(id: UUID) throws
    func reorderWishlist(ids: [UUID]) throws
    func moveWishlistItemToCollection(id: UUID, confirmation: MoveToCollectionDraft) throws -> Watch
    func photoData(path: String) -> Data?
    func setPicture(_ picture: WatchPicture, watchID: UUID)
    /// Values a watch that has none. It never replaces a value.
    func setPrice(_ estimate: ScanEstimate, watchID: UUID)
    func startTrial(plan: EntitlementState.Plan, offer: EntitlementState.Offer)
    func continueFree()
    func restorePurchases() -> EntitlementState
    func applyEntitlementState(_ state: EntitlementState)
    func redeemInvite(inviteeID: UUID) -> InviteGateState
    func redeemFriendCode(_ code: String) throws -> Referral
    func createFeedPost(_ draft: FeedPostDraft) throws -> FeedPost
    func updateFeedPost(id: UUID, with draft: FeedPostDraft) throws -> FeedPost
    func deleteFeedPost(id: UUID) throws
    func setFollowing(_ collectorID: UUID, _ isFollowing: Bool) throws
    func simulateNewFollower() -> MessageCollector?
    func postWear(entryID: UUID) throws -> FeedPost
    func toggleLike(postID: UUID) throws -> FeedPost
    func addComment(postID: UUID, replyingTo replyID: UUID?, body: String) throws -> FeedComment
    func toggleCommentLike(commentID: UUID) throws -> FeedComment
    func deleteComment(commentID: UUID) throws
    func markNotificationsRead()
    func simulateFeedActivity() -> [FeedNotification]
    func reportContent(_ target: ReportTarget, reason: String, details: String?) throws -> ContentReport
    func blockUser(blockedID: UUID, displayName: String, handle: String) throws -> BlockedUser
    func unblockUser(blockedID: UUID) throws
    /// `nil` removes the photo.
    func setAvatar(_ jpeg: Data?) throws
    func updateProfile(displayName: String, handle: String, bio: String?)
    func setShowsCollectionValue(_ isShown: Bool)
    func setDailyWearReminder(_ enabled: Bool)
    func updatePreferences(_ preferences: CollectorPreferences)
    func setTesterFeedProgress(_ count: Int)
    func setTesterPlan(_ plan: EntitlementState.Plan, offer: EntitlementState.Offer)
    func deleteAccount()
    func markNotificationPromptShown()
    func seedDemoCollection()
    func resetForTesting()
}

extension SupabaseService {
    func logWear(watchID: UUID, on date: Date, note: String?) throws -> WearLogEntry {
        try logWear(watchID: watchID, on: date, note: note, photoData: nil)
    }
}

final class StubSupabaseService: SupabaseService {
    private var store = LocalStore.fresh()

    init() {
        LocalStoreMutations.seedFeedIfNeeded(in: &store)
    }

    func loadSnapshot() -> AppSnapshot {
        snapshot(from: store)
    }

    func track(_ event: AnalyticsEvent) {
        store.events.append(event)
    }

    func persistOnboarding(_ onboarding: OnboardingState, profile: Profile) {
        store.onboarding = onboarding
        store.profile = profile
    }

    func identifyWatch(sampleID: String) async -> WatchIdentificationResult {
        PlaceholderWatchIdentifier.identify(sampleID: sampleID)
    }

    func savePhoto(_ data: Data, watchID: UUID) throws -> String {
        "memory://\(watchID.uuidString)"
    }

    func addWatch(_ draft: WatchDraft) throws -> Watch {
        try LocalStoreMutations.insertWatch(from: draft, into: &store)
    }

    func updateWatch(_ watch: Watch) throws {
        guard let index = store.watches.firstIndex(where: { $0.id == watch.id }) else {
            throw LocalStoreError.watchNotFound
        }
        store.watches[index] = watch
    }

    func deleteWatch(id: UUID) throws {
        LocalStoreMutations.deleteWatch(id: id, from: &store)
    }

    func logWear(watchID: UUID, on date: Date, note: String?, photoData: Data? = nil) throws -> WearLogEntry {
        var photoPath: String?
        if let photoData {
            photoPath = try savePhoto(photoData, watchID: UUID())
        }
        return try LocalStoreMutations.logWear(
            watchID: watchID,
            on: date,
            note: note,
            photoPath: photoPath,
            in: &store
        )
    }

    func addWishlistItem(_ draft: WishlistDraft) throws -> WishlistItem {
        LocalStoreMutations.addWishlistItem(draft, to: &store)
    }

    func updateWishlistItem(_ item: WishlistItem) throws {
        try LocalStoreMutations.updateWishlistItem(item, in: &store)
    }

    func deleteWishlistItem(id: UUID) throws {
        try LocalStoreMutations.deleteWishlistItem(id: id, from: &store)
    }

    func reorderWishlist(ids: [UUID]) throws {
        try LocalStoreMutations.reorderWishlist(ids: ids, in: &store)
    }

    func moveWishlistItemToCollection(id: UUID, confirmation: MoveToCollectionDraft) throws -> Watch {
        try LocalStoreMutations.moveWishlistItemToCollection(id: id, confirmation: confirmation, in: &store)
    }

    func photoData(path: String) -> Data? {
        nil
    }

    func setPicture(_ picture: WatchPicture, watchID: UUID) {
        guard let index = store.watches.firstIndex(where: { $0.id == watchID }) else { return }
        store.watches[index].picture = picture
    }

    func setPrice(_ estimate: ScanEstimate, watchID: UUID) {
        LocalStoreMutations.setPrice(estimate, watchID: watchID, in: &store)
    }

    func startTrial(plan: EntitlementState.Plan, offer: EntitlementState.Offer) {
        store.entitlementState.startTrial(plan: plan, offer: offer)
    }

    func continueFree() {
        store.entitlementState.continueFree()
    }

    func restorePurchases() -> EntitlementState {
        store.entitlementState.restorePurchases()
        return store.entitlementState
    }

    func applyEntitlementState(_ state: EntitlementState) {
        store.entitlementState = state
    }

    func redeemInvite(inviteeID: UUID) -> InviteGateState {
        store.inviteGate.redeem(inviteeID: inviteeID)
        LocalStoreMutations.unlockFeedIfNeeded(in: &store)
        return store.inviteGate
    }

    func redeemFriendCode(_ code: String) throws -> Referral {
        try LocalStoreMutations.redeemFriendCode(code, in: &store)
    }

    func createFeedPost(_ draft: FeedPostDraft) throws -> FeedPost {
        try LocalStoreMutations.createFeedPost(draft, photoPath: nil, in: &store)
    }

    func updateFeedPost(id: UUID, with draft: FeedPostDraft) throws -> FeedPost {
        try LocalStoreMutations.updateFeedPost(id: id, with: draft, photoPath: draft.keptPhotoPath, in: &store)
    }

    func deleteFeedPost(id: UUID) throws {
        _ = try LocalStoreMutations.deleteFeedPost(id: id, in: &store)
    }

    func setFollowing(_ collectorID: UUID, _ isFollowing: Bool) throws {
        try LocalStoreMutations.setFollowing(collectorID, isFollowing, in: &store)
    }

    func simulateNewFollower() -> MessageCollector? {
        LocalStoreMutations.simulateNewFollower(in: &store)
    }

    func postWear(entryID: UUID) throws -> FeedPost {
        try LocalStoreMutations.postWear(entryID: entryID, in: &store)
    }

    func toggleLike(postID: UUID) throws -> FeedPost {
        try LocalStoreMutations.toggleLike(postID: postID, in: &store)
    }

    func addComment(postID: UUID, replyingTo replyID: UUID?, body: String) throws -> FeedComment {
        try LocalStoreMutations.addComment(postID: postID, replyingTo: replyID, body: body, in: &store)
    }

    func toggleCommentLike(commentID: UUID) throws -> FeedComment {
        try LocalStoreMutations.toggleCommentLike(commentID: commentID, in: &store)
    }

    func deleteComment(commentID: UUID) throws {
        try LocalStoreMutations.deleteComment(commentID: commentID, in: &store)
    }

    func markNotificationsRead() {
        LocalStoreMutations.markNotificationsRead(in: &store)
    }

    func simulateFeedActivity() -> [FeedNotification] {
        LocalStoreMutations.simulateFeedActivity(in: &store)
    }

    func reportContent(_ target: ReportTarget, reason: String, details: String?) throws -> ContentReport {
        try LocalStoreMutations.reportContent(target, reason: reason, details: details, in: &store)
    }

    func blockUser(blockedID: UUID, displayName: String, handle: String) throws -> BlockedUser {
        try LocalStoreMutations.blockUser(
            blockedID: blockedID,
            displayName: displayName,
            handle: handle,
            in: &store
        )
    }

    func unblockUser(blockedID: UUID) throws {
        try LocalStoreMutations.unblockUser(blockedID: blockedID, in: &store)
    }

    func setAvatar(_ jpeg: Data?) throws {
        store.profile.avatarURL = jpeg == nil ? nil : "memory://avatar"
    }

    func updateProfile(displayName: String, handle: String, bio: String?) {
        LocalStoreMutations.updateProfile(displayName: displayName, handle: handle, bio: bio, in: &store)
    }

    func setShowsCollectionValue(_ isShown: Bool) {
        store.profile.showCollectionValue = isShown
    }

    func setDailyWearReminder(_ enabled: Bool) {
        store.dailyWearReminderEnabled = enabled
    }

    func updatePreferences(_ preferences: CollectorPreferences) {
        store.preferences = preferences
    }

    func setTesterFeedProgress(_ count: Int) {
        LocalStoreMutations.setFeedProgress(count, in: &store)
    }

    func setTesterPlan(_ plan: EntitlementState.Plan, offer: EntitlementState.Offer) {
        LocalStoreMutations.setPlan(plan, offer: offer, in: &store)
    }

    func deleteAccount() {
        resetForTesting()
    }

    func markNotificationPromptShown() {
        store.onboarding.notificationPromptShown = true
    }

    func seedDemoCollection() {
        store = LocalStore.fresh()
        store.onboarding.completed = true
        store.onboarding.currentStep = .done
        store.onboarding.usedDemoCollection = false
        store.onboarding.notificationPromptShown = true
        for reference in [SampleWatchCatalog.rolexSubmariner, SampleWatchCatalog.omegaSpeedmaster] {
            let result = reference.identification(confidence: reference.sampleConfidence)
            let draft = WatchDraft(
                brand: result.brand,
                model: result.model,
                reference: result.referenceNumber,
                costCents: reference.estimatedMarketValueCents.map { $0 - 40_000 },
                identificationStatus: .identified,
                identificationConfidence: result.confidence,
                artworkStyle: result.artworkStyle,
                photoPath: nil,
                estimatedMarketValueCents: result.estimatedMarketValueCents,
                historicalSeries: result.historicalSeries
            )
            _ = try? addWatch(draft)
        }
        store.onboarding.usedDemoCollection = true
    }

    func resetForTesting() {
        store = LocalStore.fresh()
        LocalStoreMutations.seedFeedIfNeeded(in: &store)
    }
}

func snapshot(from store: LocalStore) -> AppSnapshot {
    AppSnapshot(
        profile: store.profile,
        watches: store.watches,
        valuations: store.valuations,
        wishlist: LocalStoreMutations.rankedWishlist(store.wishlist),
        wearLogs: store.wearLogs.sorted { $0.wornOn > $1.wornOn },
        feedPosts: store.visibleFeedPosts,
        entitlement: store.entitlementState.asEntitlement(userID: store.profile.id),
        entitlementState: store.entitlementState,
        inviteGate: store.inviteGate,
        onboarding: store.onboarding,
        acceptedInviteCount: store.inviteGate.acceptedCount,
        events: store.events,
        referrals: store.referrals,
        reports: store.reports,
        blockedUsers: store.blockedUsers.sorted { $0.createdAt > $1.createdAt },
        dailyWearReminderEnabled: store.dailyWearReminderEnabled,
        preferences: store.preferences,
        comments: store.visibleComments,
        notifications: store.visibleNotifications,
        follows: store.visibleFollows
    )
}

func makeWatch(from draft: WatchDraft, ownerID: UUID, now: Date = Date()) -> Watch {
    return Watch(
        id: UUID(),
        userID: ownerID,
        brand: draft.brand,
        model: draft.model,
        reference: draft.reference.isEmpty ? nil : draft.reference,
        costCents: draft.costCents,
        currencyCode: CurrencyMath.usd,
        monthBought: draft.monthBought ?? now,
        hasBox: draft.hasBox,
        hasPapers: draft.hasPapers,
        condition: draft.condition,
        personalNotes: draft.personalNotes,
        photoPaths: draft.photoPath.map { [$0] } ?? [],
        artworkStyle: draft.artworkStyle,
        identificationStatus: draft.identificationStatus,
        identificationConfidence: draft.identificationConfidence,
        createdAt: now,
        updatedAt: now,
        picture: draft.picture,
        price: draft.price
    )
}

func valuations(for watch: Watch, draft: WatchDraft, now: Date = Date()) -> [WatchValuation] {
    if draft.historicalSeries.isEmpty {
        guard let valueCents = draft.estimatedMarketValueCents else { return [] }
        return [
            WatchValuation(
                id: UUID(),
                watchID: watch.id,
                valuedAt: now,
                estimatedValueCents: valueCents,
                currency: CurrencyMath.usd,
                // The insert policy accepts `sample`, `manual` and `catalog` only.
                source: draft.identificationStatus == .manual ? "manual" : draft.picture == nil ? "sample" : "catalog",
                isSample: draft.identificationStatus != .manual && draft.picture == nil,
                createdAt: now
            )
        ]
    }
    return draft.historicalSeries.map { point in
        WatchValuation(
            id: UUID(),
            watchID: watch.id,
            valuedAt: point.date,
            estimatedValueCents: point.valueCents,
            currency: CurrencyMath.usd,
            source: "sample",
            isSample: true,
            createdAt: now
        )
    }
}
