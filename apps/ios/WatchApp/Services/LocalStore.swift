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
        preferences: CollectorPreferences = .default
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
            showCollectionValue: false,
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

    var isFeedUnlocked: Bool {
        profile.feedUnlockedAt != nil || inviteGate.isUnlocked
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
        // The wishlist price is what the collector wants to pay, so market value wins.
        let estimated = catalog?.estimatedMarketValueCents
            ?? item.estimatedPriceCents
            ?? confirmation.costCents
            ?? 0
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
            identificationStatus: catalog == nil ? .manual : .identified,
            identificationConfidence: catalog?.sampleConfidence,
            artworkStyle: item.artworkStyle == .generic ? (catalog?.artworkStyle ?? .generic) : item.artworkStyle,
            photoPath: nil,
            estimatedMarketValueCents: estimated,
            historicalSeries: series,
            hasBox: confirmation.hasBox,
            hasPapers: confirmation.hasPapers,
            condition: nil,
            personalNotes: confirmation.personalNotes ?? item.notes,
            monthBought: confirmation.monthBought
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
        if store.feedSeeded { return }
        let existingIDs = Set(store.feedPosts.map(\.id))
        for post in FeedSeed.posts(now: now) where !existingIDs.contains(post.id) {
            store.feedPosts.append(post)
        }
        store.feedSeeded = true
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
        _ = store.inviteGate.redeem(inviteeID: inviteeID)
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
        unlockFeedIfNeeded(in: &store, now: now)
        return referral
    }

    static func createFeedPost(
        _ draft: FeedPostDraft,
        photoPath: String?,
        in store: inout LocalStore,
        now: Date = Date()
    ) throws -> FeedPost {
        guard store.isFeedUnlocked || draft.allowsWhileLocked else { throw LocalStoreError.feedLocked }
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

        let post = FeedPost(
            id: UUID(),
            authorID: store.profile.id,
            watchID: watchID,
            wishlistItemID: nil,
            imageURL: nil,
            rating: tenths.flatMap(FeedRating.schemaRating(fromTenths:)),
            description: caption,
            createdAt: now,
            updatedAt: now,
            authorDisplayName: store.profile.resolvedDisplayName,
            authorHandle: store.profile.resolvedHandle,
            watchName: watchName ?? "Wrist shot",
            artworkStyle: artwork ?? .generic,
            photoPath: photoPath,
            ratingTenths: tenths,
            likeCount: 0,
            likedByMe: false
        )
        store.feedPosts.insert(post, at: 0)
        return post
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

    static func reportPost(
        postID: UUID,
        reason: String,
        details: String?,
        in store: inout LocalStore,
        now: Date = Date()
    ) throws -> ContentReport {
        guard store.feedPosts.contains(where: { $0.id == postID }) else {
            throw LocalStoreError.postNotFound
        }
        let report = ContentReport(
            id: UUID(),
            reporterID: store.profile.id,
            targetType: .post,
            targetID: postID,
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
        store.entitlementState.offer = plan == .free ? .listPrice : offer
        if plan != .free {
            store.entitlementState.lastPurchasedPlan = plan
            store.entitlementState.lastPurchasedOffer = offer
        }
        store.entitlementState.updatedAt = now
    }
}
