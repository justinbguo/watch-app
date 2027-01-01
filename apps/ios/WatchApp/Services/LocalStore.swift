import Foundation

struct LocalStore: Codable {
    var profile: Profile
    var watches: [Watch]
    var valuations: [WatchValuation]
    var wishlist: [WishlistItem]
    var wearLogs: [WearLogEntry]
    var feedPosts: [FeedPost]
    var entitlementState: EntitlementState
    var inviteGate: InviteGateState
    var onboarding: OnboardingState
    var events: [AnalyticsEvent]
    var referrals: [Referral]
    var reports: [ContentReport]
    var blockedUsers: [BlockedUser]
    var dailyWearReminderEnabled: Bool
    var feedSeeded: Bool
    var preferences: CollectorPreferences
    var comments: [FeedComment]
    var commentsSeeded: Bool
    var notifications: [FeedNotification]
    var follows: [Follow]
    var followsSeeded: Bool
    /// Stores saved before the Edit Profile switch hold `false` that nobody chose.
    var valueVisibilityMigrated: Bool
    var sync = SyncState()
    var feedSync = FeedSyncState()

    enum CodingKeys: String, CodingKey {
        case profile
        case watches
        case valuations
        case wishlist
        case wearLogs
        case feedPosts
        case entitlementState
        case inviteGate
        case onboarding
        case events
        case referrals
        case reports
        case blockedUsers
        case dailyWearReminderEnabled
        case feedSeeded
        case preferences
        case comments
        case commentsSeeded
        case notifications
        case follows
        case followsSeeded
        case valueVisibilityMigrated
        case sync
        case feedSync
    }

    init(
        profile: Profile,
        watches: [Watch],
        valuations: [WatchValuation],
        wishlist: [WishlistItem],
        wearLogs: [WearLogEntry],
        feedPosts: [FeedPost],
        entitlementState: EntitlementState,
        inviteGate: InviteGateState,
        onboarding: OnboardingState,
        events: [AnalyticsEvent],
        referrals: [Referral] = [],
        reports: [ContentReport] = [],
        blockedUsers: [BlockedUser] = [],
        dailyWearReminderEnabled: Bool = false,
        feedSeeded: Bool = false,
        preferences: CollectorPreferences = .default,
        comments: [FeedComment] = [],
        commentsSeeded: Bool = false,
        notifications: [FeedNotification] = [],
        follows: [Follow] = [],
        followsSeeded: Bool = false,
        valueVisibilityMigrated: Bool = true
    ) {
        self.profile = profile
        self.watches = watches
        self.valuations = valuations
        self.wishlist = wishlist
        self.wearLogs = wearLogs
        self.feedPosts = feedPosts
        self.entitlementState = entitlementState
        self.inviteGate = inviteGate
        self.onboarding = onboarding
        self.events = events
        self.referrals = referrals
        self.reports = reports
        self.blockedUsers = blockedUsers
        self.dailyWearReminderEnabled = dailyWearReminderEnabled
        self.feedSeeded = feedSeeded
        self.preferences = preferences
        self.comments = comments
        self.commentsSeeded = commentsSeeded
        self.notifications = notifications
        self.follows = follows
        self.followsSeeded = followsSeeded
        self.valueVisibilityMigrated = valueVisibilityMigrated
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        profile = try container.decode(Profile.self, forKey: .profile)
        watches = try container.decode([Watch].self, forKey: .watches)
        valuations = try container.decode([WatchValuation].self, forKey: .valuations)
        wishlist = try container.decode([WishlistItem].self, forKey: .wishlist)
        wearLogs = try container.decodeIfPresent([WearLogEntry].self, forKey: .wearLogs) ?? []
        feedPosts = try container.decode([FeedPost].self, forKey: .feedPosts)
        entitlementState = try container.decode(EntitlementState.self, forKey: .entitlementState)
        inviteGate = try container.decode(InviteGateState.self, forKey: .inviteGate)
        onboarding = try container.decode(OnboardingState.self, forKey: .onboarding)
        events = try container.decode([AnalyticsEvent].self, forKey: .events)
        referrals = try container.decodeIfPresent([Referral].self, forKey: .referrals) ?? []
        reports = try container.decodeIfPresent([ContentReport].self, forKey: .reports) ?? []
        blockedUsers = try container.decodeIfPresent([BlockedUser].self, forKey: .blockedUsers) ?? []
        dailyWearReminderEnabled = try container.decodeIfPresent(Bool.self, forKey: .dailyWearReminderEnabled) ?? false
        feedSeeded = try container.decodeIfPresent(Bool.self, forKey: .feedSeeded) ?? false
        preferences = try container.decodeIfPresent(CollectorPreferences.self, forKey: .preferences) ?? .default
        comments = try container.decodeIfPresent([FeedComment].self, forKey: .comments) ?? []
        commentsSeeded = try container.decodeIfPresent(Bool.self, forKey: .commentsSeeded) ?? false
        notifications = try container.decodeIfPresent([FeedNotification].self, forKey: .notifications) ?? []
        follows = try container.decodeIfPresent([Follow].self, forKey: .follows) ?? []
        followsSeeded = try container.decodeIfPresent(Bool.self, forKey: .followsSeeded) ?? false
        if try container.decodeIfPresent(Bool.self, forKey: .valueVisibilityMigrated) != true {
            profile.showCollectionValue = true
        }
        valueVisibilityMigrated = true
        sync = try container.decodeIfPresent(SyncState.self, forKey: .sync) ?? SyncState()
        feedSync = try container.decodeIfPresent(FeedSyncState.self, forKey: .feedSync) ?? FeedSyncState()
    }

    static func fresh(now: Date = Date()) -> LocalStore {
        let inviteCode = Profile.makeInviteCode()
        let profile = Profile(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            displayName: "Collector",
            avatarURL: nil,
            bio: nil,
            inviteCode: inviteCode,
            onboardingWatchCount: nil,
            favoriteMakers: [],
            preferredPriceMinCents: nil,
            preferredPriceMaxCents: nil,
            preferredCaseWidthMm: nil,
            preferredColors: [],
            showCollectionValue: true,
            feedUnlockedAt: nil,
            createdAt: now,
            updatedAt: now,
            handle: Profile.defaultHandle
        )
        return LocalStore(
            profile: profile,
            watches: [],
            valuations: [],
            wishlist: [],
            wearLogs: [],
            feedPosts: [],
            entitlementState: .free(now: now),
            inviteGate: InviteGateState(inviteCode: profile.inviteCode),
            onboarding: .fresh,
            events: []
        )
    }

    var blockedIDs: Set<UUID> {
        Set(blockedUsers.map(\.blockedID))
    }

    var visibleFeedPosts: [FeedPost] {
        feedPosts
            .filter { !blockedIDs.contains($0.authorID) }
            .sorted { $0.createdAt > $1.createdAt }
    }

    /// Hiding a blocked collector's comment also hides the replies under it.
    var visibleComments: [FeedComment] {
        let allowed = comments.filter { !blockedIDs.contains($0.author.id) }
        let allowedIDs = Set(allowed.map(\.id))
        return allowed.filter { comment in comment.parentID.map(allowedIDs.contains) ?? true }
    }

    var visibleNotifications: [FeedNotification] {
        notifications
            .filter { !blockedIDs.contains($0.actor.id) }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var visibleFollows: [Follow] {
        follows.filter { !blockedIDs.contains($0.followerID) && !blockedIDs.contains($0.followeeID) }
    }

    var currentCollector: MessageCollector {
        MessageCollector(
            id: profile.id,
            displayName: profile.resolvedDisplayName,
            handle: profile.resolvedHandle
        )
    }

    var isFeedUnlocked: Bool {
        profile.feedUnlockedAt != nil || inviteGate.isUnlocked || entitlementState.grantsPaidAccess
    }
}

enum LocalStoreError: Error, Equatable {
    case watchLimitReached
    case watchNotFound
    case wishlistItemNotFound
    case feedLocked
    case invalidFeedPost
    case invalidRating
    case postNotFound
    case commentNotFound
    case invalidComment
    case collectorNotFound
    case cannotBlockSelf
    case userNotBlocked
}

enum LocalStoreMutations {
    static let testerInviteeIDs: [UUID] = [
        UUID(uuidString: "00000000-0000-0000-0000-0000000000a1")!,
        UUID(uuidString: "00000000-0000-0000-0000-0000000000a2")!,
        UUID(uuidString: "00000000-0000-0000-0000-0000000000a3")!
    ]

    static func rankedWishlist(_ items: [WishlistItem]) -> [WishlistItem] {
        items.sorted { lhs, rhs in
            if lhs.rank == rhs.rank {
                return lhs.createdAt < rhs.createdAt
            }
            return lhs.rank < rhs.rank
        }
    }

    static func addWishlistItem(_ draft: WishlistDraft, to store: inout LocalStore, now: Date = Date()) -> WishlistItem {
        let nextRank = (store.wishlist.map(\.rank).max() ?? -1) + 1
        let item = WishlistItem(
            id: UUID(),
            userID: store.profile.id,
            brand: draft.brand,
            model: draft.model,
            reference: draft.reference.isEmpty ? nil : draft.reference,
            photoURL: nil,
            estimatedPriceCents: draft.estimatedPriceCents,
            currencyCode: CurrencyMath.usd,
            rating: nil,
            notes: draft.notes,
            createdAt: now,
            updatedAt: now,
            rank: nextRank,
            artworkStyle: draft.artworkStyle
        )
        store.wishlist.append(item)
        store.wishlist = rankedWishlist(store.wishlist)
        return item
    }

    static func updateWishlistItem(_ item: WishlistItem, in store: inout LocalStore, now: Date = Date()) throws {
        guard let index = store.wishlist.firstIndex(where: { $0.id == item.id }) else {
            throw LocalStoreError.wishlistItemNotFound
        }
        var updated = item
        updated.updatedAt = now
        store.wishlist[index] = updated
        store.wishlist = rankedWishlist(store.wishlist)
    }

    static func deleteWishlistItem(id: UUID, from store: inout LocalStore) throws {
        guard store.wishlist.contains(where: { $0.id == id }) else {
            throw LocalStoreError.wishlistItemNotFound
        }
        store.wishlist.removeAll { $0.id == id }
        reindexWishlistRanks(in: &store)
    }

    static func reorderWishlist(ids: [UUID], in store: inout LocalStore, now: Date = Date()) throws {
        let currentIDs = Set(store.wishlist.map(\.id))
        guard Set(ids) == currentIDs, ids.count == store.wishlist.count else {
            throw LocalStoreError.wishlistItemNotFound
        }
        var byID = Dictionary(uniqueKeysWithValues: store.wishlist.map { ($0.id, $0) })
        store.wishlist = ids.enumerated().compactMap { index, id in
            guard var item = byID[id] else { return nil }
            item.rank = index
            item.updatedAt = now
            byID[id] = item
            return item
        }
    }

    static func reindexWishlistRanks(in store: inout LocalStore) {
        store.wishlist = rankedWishlist(store.wishlist).enumerated().map { index, item in
            var copy = item
            copy.rank = index
            return copy
        }
    }

    static func replaceDemoCollectionIfNeeded(in store: inout LocalStore) {
        guard SampleWatchCatalog.isDemoCollection(
            usedDemoCollection: store.onboarding.usedDemoCollection,
            watches: store.watches
        ) else { return }
        store.watches = []
        store.valuations = []
        store.wearLogs = []
        store.onboarding.usedDemoCollection = false
    }

    static func insertWatch(from draft: WatchDraft, into store: inout LocalStore, now: Date = Date()) throws -> Watch {
        replaceDemoCollectionIfNeeded(in: &store)
        guard store.entitlementState.canAddWatch(currentCount: store.watches.count) else {
            throw LocalStoreError.watchLimitReached
        }
        var resolved = draft
        let watchID = UUID()
        if let path = draft.photoPath, path.hasPrefix("pending:") {
            resolved.photoPath = String(path.dropFirst("pending:".count))
        }
        var watch = makeWatch(from: resolved, ownerID: store.profile.id, now: now)
        watch.id = watchID
        store.watches.insert(watch, at: 0)
        store.valuations.append(contentsOf: valuations(for: watch, draft: resolved, now: now))
        return watch
    }

    static func moveWishlistItemToCollection(
        id: UUID,
        confirmation: MoveToCollectionDraft,
        in store: inout LocalStore,
        now: Date = Date()
    ) throws -> Watch {
        guard let item = store.wishlist.first(where: { $0.id == id }) else {
            throw LocalStoreError.wishlistItemNotFound
        }
        replaceDemoCollectionIfNeeded(in: &store)
        guard store.entitlementState.canAddWatch(currentCount: store.watches.count) else {
            throw LocalStoreError.watchLimitReached
        }

        let catalog = SampleWatchCatalog.all.first { reference in
            reference.referenceNumber == item.reference
                || (reference.brand == item.brand && reference.model == item.model)
        }
        let listed = catalog ?? WishlistDiscovery.catalogSample(for: item)
        // The wishlist price is what the collector wants to pay, so market value wins.
        let estimated = listed?.estimatedMarketValueCents
            ?? item.estimatedPriceCents
            ?? confirmation.costCents
        let series: [PricePoint]
        if let catalog {
            series = catalog.identification(confidence: catalog.sampleConfidence, now: now).historicalSeries
        } else {
            series = []
        }

        let draft = WatchDraft(
            brand: item.brand ?? "Unknown",
            model: item.model ?? "Watch",
            reference: item.reference ?? "",
            costCents: confirmation.costCents ?? item.estimatedPriceCents,
            identificationStatus: listed == nil ? .manual : .identified,
            identificationConfidence: listed?.sampleConfidence,
            artworkStyle: item.artworkStyle == .generic ? (catalog?.artworkStyle ?? .generic) : item.artworkStyle,
            photoPath: nil,
            estimatedMarketValueCents: estimated,
            historicalSeries: series,
            hasBox: confirmation.hasBox,
            hasPapers: confirmation.hasPapers,
            condition: nil,
            personalNotes: confirmation.personalNotes ?? item.notes,
            monthBought: confirmation.monthBought,
            picture: listed?.picture
        )
        let watch = try insertWatch(from: draft, into: &store, now: now)
        store.wishlist.removeAll { $0.id == id }
        reindexWishlistRanks(in: &store)
        return watch
    }

    static func logWear(
        watchID: UUID,
        on date: Date,
        note: String? = nil,
        photoPath: String? = nil,
        in store: inout LocalStore,
        now: Date = Date(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) throws -> WearLogEntry {
        guard store.watches.contains(where: { $0.id == watchID }) else {
            throw LocalStoreError.watchNotFound
        }
        let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let resolvedNote = trimmed.isEmpty ? nil : trimmed
        // One wear per watch per day. Logging again replaces that day's note and photo.
        if let index = store.wearLogs.firstIndex(where: {
            $0.watchID == watchID && calendar.isDate($0.wornOn, inSameDayAs: date)
        }) {
            store.wearLogs[index].note = resolvedNote
            if let photoPath {
                store.wearLogs[index].photoPath = photoPath
            }
            return store.wearLogs[index]
        }
        let entry = WearLogEntry(
            id: UUID(),
            watchID: watchID,
            wornOn: date,
            createdAt: now,
            note: resolvedNote,
            photoPath: photoPath
        )
        store.wearLogs.append(entry)
        return entry
    }

    static func setPrice(_ estimate: ScanEstimate, watchID: UUID, in store: inout LocalStore, now: Date = Date()) {
        guard let index = store.watches.firstIndex(where: { $0.id == watchID }),
              !store.valuations.contains(where: { $0.watchID == watchID }) else { return }
        store.watches[index].price?.sources = estimate.sources ?? []
        store.watches[index].price?.pricedOn = estimate.pricedOn
        store.watches[index].price?.hasOtherColors = estimate.hasOtherColors
        store.valuations.append(WatchValuation(
            id: UUID(),
            watchID: watchID,
            valuedAt: now,
            estimatedValueCents: estimate.valueCents,
            currency: estimate.currencyCode,
            // The insert policy accepts `sample`, `manual` and `catalog` only.
            source: "catalog",
            isSample: false,
            createdAt: now
        ))
    }

    static func deleteWatch(id: UUID, from store: inout LocalStore) {
        store.watches.removeAll { $0.id == id }
        store.valuations.removeAll { $0.watchID == id }
        store.wearLogs.removeAll { $0.watchID == id }
    }

    static func unlockFeedIfNeeded(in store: inout LocalStore, now: Date = Date()) {
        if store.inviteGate.isUnlocked {
            store.profile.feedUnlockedAt = store.profile.feedUnlockedAt ?? now
            seedFeedIfNeeded(in: &store, now: now)
        }
    }

    static func seedFeedIfNeeded(in store: inout LocalStore, now: Date = Date()) {
        if !store.followsSeeded {
            store.follows.append(contentsOf: FeedSeed.follows(now: now))
            store.followsSeeded = true
        }
        defer { seedCommentsIfNeeded(in: &store) }
        if store.feedSeeded { return }
        let existingIDs = Set(store.feedPosts.map(\.id))
        for post in FeedSeed.posts(now: now) where !existingIDs.contains(post.id) {
            store.feedPosts.append(post)
        }
        store.feedSeeded = true
    }

    /// Tracked apart from `feedSeeded` so stores from older builds get comments too.
    private static func seedCommentsIfNeeded(in store: inout LocalStore) {
        if store.commentsSeeded { return }
        store.comments.append(contentsOf: FeedSeed.comments(for: store.feedPosts))
        store.commentsSeeded = true
    }

    static func redeemFriendCode(_ rawCode: String, in store: inout LocalStore, now: Date = Date()) throws -> Referral {
        let code = InviteGateState.normalizedCode(rawCode)
        guard !code.isEmpty else { throw InviteRedeemError.emptyCode }
        guard code != InviteGateState.normalizedCode(store.profile.inviteCode) else {
            throw InviteRedeemError.ownCode
        }
        if store.inviteGate.redeemedFriendCodes.contains(code) {
            throw InviteRedeemError.alreadyRedeemed
        }
        let inviteeID = InviteGateState.inviteeID(forFriendCode: code)
        store.inviteGate.redeemedFriendCodes.append(code)
        // Local-only unlock still counts redeemed codes as friends joined.
        // With a server gate, unlock waits until three friends redeem this collector's code.
        if !store.feedSync.usesServerGate {
            _ = store.inviteGate.redeem(inviteeID: inviteeID)
        }
        let referral = Referral(
            id: UUID(),
            inviterID: store.profile.id,
            inviteeID: inviteeID,
            inviteCode: code,
            status: .accepted,
            createdAt: now,
            acceptedAt: now,
            inviteeDisplayName: "Friend \(code.prefix(4))"
        )
        store.referrals.append(referral)
        if !store.feedSync.usesServerGate {
            unlockFeedIfNeeded(in: &store, now: now)
        }
        return referral
    }

    static func createFeedPost(
        _ draft: FeedPostDraft,
        photoPath: String?,
        in store: inout LocalStore,
        now: Date = Date()
    ) throws -> FeedPost {
        guard store.isFeedUnlocked || draft.allowsWhileLocked else { throw LocalStoreError.feedLocked }
        let content = try postContent(draft, photoPath: photoPath, in: store)
        let post = FeedPost(
            id: UUID(),
            authorID: store.profile.id,
            watchID: content.watchID,
            wishlistItemID: content.wishlistItemID,
            imageURL: nil,
            rating: content.ratingTenths.flatMap(FeedRating.schemaRating(fromTenths:)),
            description: content.caption,
            createdAt: now,
            updatedAt: now,
            authorDisplayName: store.profile.resolvedDisplayName,
            authorHandle: store.profile.resolvedHandle,
            watchName: content.watchName,
            artworkStyle: content.artworkStyle,
            photoPath: photoPath,
            ratingTenths: content.ratingTenths,
            likeCount: 0,
            likedByMe: false
        )
        store.feedPosts.insert(post, at: 0)
        return post
    }

    private struct PostContent {
        var caption: String
        var ratingTenths: Int?
        var watchID: UUID?
        var wishlistItemID: UUID?
        var watchName: String
        var artworkStyle: WatchArtworkStyle
    }

    private static func postContent(
        _ draft: FeedPostDraft,
        photoPath: String?,
        in store: LocalStore
    ) throws -> PostContent {
        let caption = draft.caption.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !caption.isEmpty else { throw LocalStoreError.invalidFeedPost }
        let tenths = draft.ratingTenths
        if let tenths, FeedRating.clampedTenths(tenths) != tenths { throw LocalStoreError.invalidRating }

        var watchName = draft.watchName
        var artwork = draft.artworkStyle
        var watchID = draft.watchID
        if let watchID, let watch = store.watches.first(where: { $0.id == watchID }) {
            watchName = watch.displayName
            artwork = watch.artworkStyle
        } else if draft.watchID != nil && photoPath == nil && draft.photoData == nil {
            throw LocalStoreError.watchNotFound
        } else if watchID != nil && store.watches.contains(where: { $0.id == watchID }) == false {
            watchID = nil
        }

        var wishlistItemID: UUID?
        if let itemID = draft.wishlistItemID {
            if let item = store.wishlist.first(where: { $0.id == itemID }) {
                wishlistItemID = item.id
                watchName = item.displayName
                artwork = item.artworkStyle
            } else if photoPath == nil && draft.photoData == nil {
                throw LocalStoreError.watchNotFound
            }
        }

        return PostContent(
            caption: caption,
            ratingTenths: tenths,
            watchID: watchID,
            wishlistItemID: wishlistItemID,
            watchName: watchName ?? "Wrist shot",
            artworkStyle: artwork ?? .generic
        )
    }

    /// Works while the Feed is locked, because a wear can post before the unlock.
    static func updateFeedPost(
        id: UUID,
        with draft: FeedPostDraft,
        photoPath: String?,
        in store: inout LocalStore,
        now: Date = Date()
    ) throws -> FeedPost {
        let index = try ownPostIndex(id, in: store)
        let content = try postContent(draft, photoPath: photoPath, in: store)
        store.feedPosts[index].watchID = content.watchID
        store.feedPosts[index].wishlistItemID = content.wishlistItemID
        store.feedPosts[index].watchName = content.watchName
        store.feedPosts[index].artworkStyle = content.artworkStyle
        store.feedPosts[index].description = content.caption
        store.feedPosts[index].photoPath = photoPath
        store.feedPosts[index].ratingTenths = content.ratingTenths
        store.feedPosts[index].rating = content.ratingTenths.flatMap(FeedRating.schemaRating(fromTenths:))
        store.feedPosts[index].updatedAt = now
        syncWear(with: store.feedPosts[index], in: &store)
        return store.feedPosts[index]
    }

    /// A later wear edit rewrites its post, so the wear must hold the same photo and note.
    private static func syncWear(with post: FeedPost, in store: inout LocalStore) {
        guard let index = store.wearLogs.firstIndex(where: { $0.feedPostID == post.id }) else { return }
        guard store.wearLogs[index].watchID == post.watchID else {
            store.wearLogs[index].feedPostID = nil
            return
        }
        store.wearLogs[index].photoPath = post.photoPath
        if store.wearLogs[index].note != nil || post.description != FeedPostDraft.wearFallbackCaption {
            store.wearLogs[index].note = post.description
        }
    }

    /// Takes the post's comments and notifications with it. The wear behind it stays.
    static func deleteFeedPost(id: UUID, in store: inout LocalStore) throws -> FeedPost {
        let post = store.feedPosts.remove(at: try ownPostIndex(id, in: store))
        store.comments.removeAll { $0.postID == id }
        store.notifications.removeAll { $0.postID == id }
        for index in store.wearLogs.indices where store.wearLogs[index].feedPostID == id {
            store.wearLogs[index].feedPostID = nil
        }
        return post
    }

    private static func ownPostIndex(_ id: UUID, in store: LocalStore) throws -> Int {
        guard let index = store.feedPosts.firstIndex(where: {
            $0.id == id && $0.authorID == store.profile.id
        }) else {
            throw LocalStoreError.postNotFound
        }
        return index
    }

    static func setFollowing(
        _ collectorID: UUID,
        _ isFollowing: Bool,
        in store: inout LocalStore,
        now: Date = Date()
    ) throws {
        guard FeedSeed.profiles.contains(where: { $0.id == collectorID }),
              !store.blockedIDs.contains(collectorID) else {
            throw LocalStoreError.collectorNotFound
        }
        store.follows.removeAll { $0.followerID == store.profile.id && $0.followeeID == collectorID }
        if isFollowing {
            store.follows.append(Follow(followerID: store.profile.id, followeeID: collectorID, createdAt: now))
        }
    }

    /// Tester control. The next sample collector who does not follow you yet does.
    static func simulateNewFollower(in store: inout LocalStore, now: Date = Date()) -> MessageCollector? {
        let me = store.profile.id
        let current = Set(store.follows.filter { $0.followeeID == me }.map(\.followerID))
        guard let actor = FeedSeed.profiles.map(\.collector).first(where: {
            !store.blockedIDs.contains($0.id) && !current.contains($0.id)
        }) else { return nil }
        store.follows.append(Follow(followerID: actor.id, followeeID: me, createdAt: now))
        store.notifications.append(FeedNotification(id: UUID(), kind: .follow, actor: actor, createdAt: now))
        return actor
    }

    /// Shares a wear's photo and description. A wear that already has a post
    /// updates it, so editing today's wear never posts twice.
    static func postWear(entryID: UUID, in store: inout LocalStore, now: Date = Date()) throws -> FeedPost {
        guard let entryIndex = store.wearLogs.firstIndex(where: { $0.id == entryID }),
              let watch = store.watches.first(where: { $0.id == store.wearLogs[entryIndex].watchID }) else {
            throw LocalStoreError.watchNotFound
        }
        let entry = store.wearLogs[entryIndex]
        let draft = FeedPostDraft.wear(of: watch, note: entry.note)
        if let postIndex = store.feedPosts.firstIndex(where: { $0.id == entry.feedPostID }) {
            store.feedPosts[postIndex].description = draft.caption
            store.feedPosts[postIndex].photoPath = entry.photoPath
            store.feedPosts[postIndex].updatedAt = now
            return store.feedPosts[postIndex]
        }
        let post = try createFeedPost(draft, photoPath: entry.photoPath, in: &store, now: now)
        store.wearLogs[entryIndex].feedPostID = post.id
        return post
    }

    static func toggleLike(postID: UUID, in store: inout LocalStore, now: Date = Date()) throws -> FeedPost {
        guard let index = store.feedPosts.firstIndex(where: { $0.id == postID }) else {
            throw LocalStoreError.postNotFound
        }
        var post = store.feedPosts[index]
        if post.likedByMe {
            post.likedByMe = false
            post.likeCount = max(0, post.likeCount - 1)
        } else {
            post.likedByMe = true
            post.likeCount += 1
        }
        post.updatedAt = now
        store.feedPosts[index] = post
        return post
    }

    /// A locked collector can still answer comments on their own wear posts.
    static func canComment(on post: FeedPost, in store: LocalStore) -> Bool {
        store.isFeedUnlocked || post.authorID == store.profile.id
    }

    static func addComment(
        postID: UUID,
        replyingTo replyID: UUID?,
        body: String,
        in store: inout LocalStore,
        now: Date = Date()
    ) throws -> FeedComment {
        guard let post = store.feedPosts.first(where: { $0.id == postID }) else {
            throw LocalStoreError.postNotFound
        }
        guard canComment(on: post, in: store) else { throw LocalStoreError.feedLocked }
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= FeedComment.characterLimit else {
            throw LocalStoreError.invalidComment
        }
        var parentID: UUID?
        if let replyID {
            guard let target = store.comments.first(where: { $0.id == replyID && $0.postID == postID }) else {
                throw LocalStoreError.commentNotFound
            }
            parentID = target.parentID ?? target.id
        }
        let comment = FeedComment(
            id: UUID(),
            postID: postID,
            parentID: parentID,
            author: store.currentCollector,
            body: trimmed,
            createdAt: now
        )
        store.comments.append(comment)
        return comment
    }

    static func toggleCommentLike(commentID: UUID, in store: inout LocalStore) throws -> FeedComment {
        guard let index = store.comments.firstIndex(where: { $0.id == commentID }) else {
            throw LocalStoreError.commentNotFound
        }
        store.comments[index].likedByMe.toggle()
        let change = store.comments[index].likedByMe ? 1 : -1
        store.comments[index].likeCount = max(0, store.comments[index].likeCount + change)
        return store.comments[index]
    }

    /// Only the author can delete. Replies under a deleted comment go with it.
    static func deleteComment(commentID: UUID, in store: inout LocalStore) throws {
        guard store.comments.contains(where: { $0.id == commentID && $0.author.id == store.profile.id }) else {
            throw LocalStoreError.commentNotFound
        }
        let removed = Set(store.comments.filter { $0.id == commentID || $0.parentID == commentID }.map(\.id))
        store.comments.removeAll { removed.contains($0.id) }
        store.notifications.removeAll { $0.commentID.map(removed.contains) ?? false }
    }

    static func markNotificationsRead(in store: inout LocalStore) {
        for index in store.notifications.indices {
            store.notifications[index].isRead = true
        }
    }

    /// Tester control. Sample collectors like and comment on your newest post and
    /// answer your newest comment. With neither, one mentions you on a sample post.
    static func simulateFeedActivity(in store: inout LocalStore, now: Date = Date()) -> [FeedNotification] {
        let actors = FeedSeed.profiles.map(\.collector).filter { !store.blockedIDs.contains($0.id) }
        guard !actors.isEmpty else { return [] }
        let round = store.notifications.count
        func actor(_ offset: Int) -> MessageCollector { actors[(round + offset) % actors.count] }

        let me = store.currentCollector
        var created: [FeedNotification] = []

        func notify(_ kind: FeedNotification.Kind, _ actor: MessageCollector, postID: UUID, commentID: UUID? = nil) {
            created.append(
                FeedNotification(
                    id: UUID(),
                    kind: kind,
                    actor: actor,
                    postID: postID,
                    commentID: commentID,
                    createdAt: now.addingTimeInterval(TimeInterval(created.count))
                )
            )
        }
        func comment(_ body: String, by actor: MessageCollector, postID: UUID, parentID: UUID? = nil) -> UUID {
            let comment = FeedComment(
                id: UUID(), postID: postID, parentID: parentID, author: actor, body: body, createdAt: now
            )
            store.comments.append(comment)
            return comment.id
        }

        let myNewestComment = store.comments
            .filter { $0.author.id == me.id }
            .max { $0.createdAt < $1.createdAt }

        if let index = store.feedPosts.indices
            .filter({ store.feedPosts[$0].authorID == me.id })
            .max(by: { store.feedPosts[$0].createdAt < store.feedPosts[$1].createdAt }) {
            let postID = store.feedPosts[index].id
            store.feedPosts[index].likeCount += 1
            notify(.like, actor(0), postID: postID)
            let id = comment("That one wears well. How long have you had it?", by: actor(1), postID: postID)
            notify(.comment, actor(1), postID: postID, commentID: id)
        }
        if let mine = myNewestComment {
            let id = comment(
                "\(me.resolvedHandle) Agreed. That is the one I would keep.",
                by: actor(2),
                postID: mine.postID,
                parentID: mine.parentID ?? mine.id
            )
            notify(.reply, actor(2), postID: mine.postID, commentID: id)
        }
        if created.isEmpty, let post = store.visibleFeedPosts.first {
            let id = comment("\(me.resolvedHandle) you would like this one.", by: actor(1), postID: post.id)
            notify(.mention, actor(1), postID: post.id, commentID: id)
        }
        store.notifications.append(contentsOf: created)
        return created
    }

    static func reportContent(
        _ target: ReportTarget,
        reason: String,
        details: String?,
        in store: inout LocalStore,
        now: Date = Date()
    ) throws -> ContentReport {
        switch target.type {
        case .post:
            guard store.feedPosts.contains(where: { $0.id == target.id }) else {
                throw LocalStoreError.postNotFound
            }
        case .comment:
            guard store.comments.contains(where: { $0.id == target.id }) else {
                throw LocalStoreError.commentNotFound
            }
        case .profile:
            guard FeedSeed.profiles.contains(where: { $0.id == target.id }) else {
                throw LocalStoreError.collectorNotFound
            }
        case .message:
            break
        }
        let report = ContentReport(
            id: UUID(),
            reporterID: store.profile.id,
            targetType: target.type,
            targetID: target.id,
            reason: reason,
            details: details,
            status: .open,
            createdAt: now
        )
        store.reports.append(report)
        return report
    }

    static func blockUser(
        blockedID: UUID,
        displayName: String,
        handle: String,
        in store: inout LocalStore,
        now: Date = Date()
    ) throws -> BlockedUser {
        guard blockedID != store.profile.id else { throw LocalStoreError.cannotBlockSelf }
        if let existing = store.blockedUsers.first(where: { $0.blockedID == blockedID }) {
            return existing
        }
        let blocked = BlockedUser(
            blockerID: store.profile.id,
            blockedID: blockedID,
            createdAt: now,
            displayName: displayName,
            handle: Profile.normalizedHandle(handle)
        )
        store.blockedUsers.append(blocked)
        // An unblock does not bring the follow back in either direction.
        store.follows.removeAll {
            ($0.followerID == blockedID && $0.followeeID == store.profile.id)
                || ($0.followerID == store.profile.id && $0.followeeID == blockedID)
        }
        return blocked
    }

    static func unblockUser(blockedID: UUID, in store: inout LocalStore) throws {
        guard store.blockedUsers.contains(where: { $0.blockedID == blockedID }) else {
            throw LocalStoreError.userNotBlocked
        }
        store.blockedUsers.removeAll { $0.blockedID == blockedID }
    }

    static func updateProfile(
        displayName: String,
        handle: String,
        bio: String?,
        in store: inout LocalStore,
        now: Date = Date()
    ) {
        let trimmedName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        store.profile.displayName = trimmedName.isEmpty ? "Collector" : trimmedName
        store.profile.handle = Profile.normalizedHandle(handle)
        let trimmedBio = bio?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        store.profile.bio = trimmedBio.isEmpty ? nil : trimmedBio
        store.profile.updatedAt = now
        refreshAuthorName(in: &store)
    }

    /// Posts and comments store the author's name, so a rename must reach them.
    static func refreshAuthorName(in store: inout LocalStore) {
        let me = store.currentCollector
        for index in store.feedPosts.indices where store.feedPosts[index].authorID == me.id {
            store.feedPosts[index].authorDisplayName = me.displayName
            store.feedPosts[index].authorHandle = me.handle
        }
        for index in store.comments.indices where store.comments[index].author.id == me.id {
            store.comments[index].author = me
        }
    }

    static func setFeedProgress(_ count: Int, in store: inout LocalStore, now: Date = Date()) {
        store.inviteGate.setAcceptedCount(count, inviteeIDs: testerInviteeIDs)
        if count >= store.inviteGate.requiredCount {
            store.profile.feedUnlockedAt = store.profile.feedUnlockedAt ?? now
            seedFeedIfNeeded(in: &store, now: now)
        } else {
            store.profile.feedUnlockedAt = nil
        }
    }

    static func setPlan(
        _ plan: EntitlementState.Plan,
        offer: EntitlementState.Offer = .listPrice,
        in store: inout LocalStore,
        now: Date = Date()
    ) {
        store.entitlementState.plan = plan
        store.entitlementState.status = .active
        store.entitlementState.trialEndsAt = nil
        store.entitlementState.expiresAt = nil
        store.entitlementState.offer = plan == .free ? .listPrice : offer
        if plan != .free {
            store.entitlementState.lastPurchasedPlan = plan
            store.entitlementState.lastPurchasedOffer = offer
        }
        store.entitlementState.updatedAt = now
    }
}
