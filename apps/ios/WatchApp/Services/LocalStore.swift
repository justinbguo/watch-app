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
        events: [AnalyticsEvent]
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
    }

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
            wearLogs: [],
            feedPosts: [],
            entitlementState: .free(now: now),
            inviteGate: InviteGateState(inviteCode: profile.inviteCode),
            onboarding: .fresh,
            events: []
        )
    }
}

enum LocalStoreError: Error, Equatable {
    case watchLimitReached
    case watchNotFound
    case wishlistItemNotFound
}

enum LocalStoreMutations {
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

    static func insertWatch(from draft: WatchDraft, into store: inout LocalStore, now: Date = Date()) throws -> Watch {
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
        guard store.entitlementState.canAddWatch(currentCount: store.watches.count) else {
            throw LocalStoreError.watchLimitReached
        }

        let catalog = SampleWatchCatalog.all.first { reference in
            reference.referenceNumber == item.reference
                || (reference.brand == item.brand && reference.model == item.model)
        }
        let estimated = item.estimatedPriceCents
            ?? catalog?.estimatedMarketValueCents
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
        in store: inout LocalStore,
        now: Date = Date(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) throws -> WearLogEntry {
        guard store.watches.contains(where: { $0.id == watchID }) else {
            throw LocalStoreError.watchNotFound
        }
        if let existing = store.wearLogs.first(where: {
            $0.watchID == watchID && calendar.isDate($0.wornOn, inSameDayAs: date)
        }) {
            return existing
        }
        let entry = WearLogEntry(id: UUID(), watchID: watchID, wornOn: date, createdAt: now)
        store.wearLogs.append(entry)
        return entry
    }

    static func deleteWatch(id: UUID, from store: inout LocalStore) {
        store.watches.removeAll { $0.id == id }
        store.valuations.removeAll { $0.watchID == id }
        store.wearLogs.removeAll { $0.watchID == id }
    }
}
