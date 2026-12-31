import Foundation

struct SyncRemoteSnapshot {
    var watches: [SyncRow] = []
    var valuations: [SyncRow] = []
    var wearLogs: [SyncRow] = []
    var wishlist: [SyncRow] = []
    var profile: SyncRow?
    var settings: SyncRow?
}

/// Everything that still has to reach the server.
struct SyncPending: Equatable {
    var deletedWatches: Set<UUID> = []
    var newWatches: Set<UUID> = []
    var editedWatches: [UUID: SyncRow] = [:]
    var valuations: Set<UUID> = []
    var deletedWearLogs: Set<UUID> = []
    var newWearLogs: Set<UUID> = []
    var editedWearLogs: [UUID: SyncRow] = [:]
    var deletedWishlist: Set<UUID> = []
    var newWishlist: Set<UUID> = []
    var editedWishlist: [UUID: SyncRow] = [:]
    var wishlistOrder: [UUID]?
    var profile: SyncRow = [:]
    var settings: SyncRow = [:]

    var isEmpty: Bool { self == SyncPending() }
}

/// Pure functions over `LocalStore`. The network code in `CloudSync` holds no merge rules.
enum SyncMerge {
    /// Three-way merge by column. A column that changed on one side takes that side.
    static func merge(base: SyncRow?, local: SyncRow, remote: SyncRow, remoteWinsTies: Bool = false) -> SyncRow {
        var merged = local
        for (column, theirs) in remote {
            guard let mine = local[column], mine != theirs else { continue }
            let before = base?[column]
            if before == mine {
                merged[column] = theirs
            } else if before != theirs, remoteWinsTies {
                merged[column] = theirs
            }
        }
        return merged
    }

    static func apply(_ remote: SyncRemoteSnapshot, to store: inout LocalStore) {
        if store.holdsDemoCollection {
            store.sync.forgetCollection()
        } else {
            applyWatches(remote, to: &store)
            applyWearLogs(remote.wearLogs, to: &store)
        }
        applyWishlist(remote.wishlist, to: &store)
        applyProfile(remote.profile, to: &store)
        applySettings(remote.settings, to: &store)
    }

    // MARK: - Collections

    private static func applyWatches(_ remote: SyncRemoteSnapshot, to store: inout LocalStore) {
        let ownerID = store.profile.id
        let result = applyRows(
            remote.watches,
            table: SyncTables.watches,
            models: &store.watches,
            shadows: &store.sync.watches
        ) { id, created, updated in
            Watch(
                id: id,
                userID: ownerID,
                currencyCode: CurrencyMath.usd,
                photoPaths: [],
                artworkStyle: .generic,
                identificationStatus: .manual,
                createdAt: created,
                updatedAt: updated
            )
        }
        for id in result.removed { LocalStoreMutations.deleteWatch(id: id, from: &store) }
        if result.added { store.watches.sort { $0.createdAt > $1.createdAt } }

        let owned = Set(store.watches.map(\.id))
        let known = Set(store.valuations.map(\.id))
        var confirmed: Set<UUID> = []
        for row in remote.valuations {
            guard let valuation = valuation(from: row) else { continue }
            confirmed.insert(valuation.id)
            if owned.contains(valuation.watchID), !known.contains(valuation.id) {
                store.valuations.append(valuation)
            }
        }
        store.sync.valuations = confirmed
    }

    private static func applyWearLogs(_ rows: [SyncRow], to store: inout LocalStore) {
        let result = applyRows(
            rows,
            table: SyncTables.wearLogs,
            models: &store.wearLogs,
            shadows: &store.sync.wearLogs
        ) { id, created, _ in
            WearLogEntry(
                id: id,
                watchID: UUID(),
                wornOn: created,
                createdAt: created
            )
        }
        store.wearLogs.removeAll { result.removed.contains($0.id) }
        let owned = Set(store.watches.map(\.id))
        store.wearLogs.removeAll { !owned.contains($0.watchID) }
        reconcileWearLogDays(rows, in: &store)
    }

    /// One wear per watch per day. A server row for that day wins the id, so a later
    /// `log_wear` upsert and this device keep the same entry.
    private static func reconcileWearLogDays(_ rows: [SyncRow], in store: inout LocalStore) {
        var remoteByDay: [String: SyncRow] = [:]
        for row in rows {
            guard let watchID = row["watch_id"]?.uuid, let day = row["worn_on"]?.string else { continue }
            remoteByDay["\(watchID.uuidString.lowercased())|\(day)"] = row
        }
        var kept: [WearLogEntry] = []
        var seenDays: Set<String> = []
        for entry in store.wearLogs {
            let day = SyncDate.day(entry.wornOn)
            let key = "\(entry.watchID.uuidString.lowercased())|\(day)"
            if seenDays.contains(key) { continue }
            seenDays.insert(key)
            if let remote = remoteByDay[key], let remoteID = remote["id"]?.uuid, remoteID != entry.id {
                var adopted = entry
                adopted.id = remoteID
                SyncTables.wearLogs.apply(SyncTables.wearLogs.shadow(fromWire: remote).values, to: &adopted)
                adopted.feedPostID = entry.feedPostID
                store.sync.wearLogs[entry.id] = nil
                store.sync.wearLogs[remoteID] = SyncTables.wearLogs.shadow(fromWire: remote)
                kept.append(adopted)
            } else {
                kept.append(entry)
            }
        }
        store.wearLogs = kept
    }

    private static func applyWishlist(_ rows: [SyncRow], to store: inout LocalStore) {
        let ownerID = store.profile.id
        let result = applyRows(
            rows,
            table: SyncTables.wishlist,
            models: &store.wishlist,
            shadows: &store.sync.wishlist
        ) { id, created, updated in
            WishlistItem(
                id: id,
                userID: ownerID,
                brand: nil,
                model: nil,
                reference: nil,
                photoURL: nil,
                estimatedPriceCents: nil,
                currencyCode: CurrencyMath.usd,
                rating: nil,
                notes: nil,
                createdAt: created,
                updatedAt: updated
            )
        }
        store.wishlist.removeAll { result.removed.contains($0.id) }
        store.wishlist = LocalStoreMutations.rankedWishlist(store.wishlist)
    }

    /// An edit beats a delete from the other side, in both directions. A delete can be repeated; lost notes cannot.
    private static func applyRows<Model: Identifiable>(
        _ rows: [SyncRow],
        table: SyncTable<Model>,
        models: inout [Model],
        shadows: inout [UUID: SyncShadow],
        make: (UUID, Date, Date) -> Model
    ) -> (removed: Set<UUID>, added: Bool) where Model.ID == UUID {
        var added = false
        var seen: Set<UUID> = []
        for row in rows {
            guard let id = row["id"]?.uuid else { continue }
            seen.insert(id)
            let remote = table.shadow(fromWire: row)
            let base = shadows[id]
            shadows[id] = remote
            if let index = models.firstIndex(where: { $0.id == id }) {
                let local = table.encode(models[index])
                table.apply(merge(base: base?.values, local: local, remote: remote.values), to: &models[index])
            } else if let base, table.changes(from: base.values, to: remote.values).isEmpty {
                continue // Deleted here, untouched there: the delete still has to upload.
            } else {
                let created = SyncDate.date(row["created_at"]) ?? Date()
                var model = make(id, created, SyncDate.date(row["updated_at"]) ?? created)
                table.apply(remote.values, to: &model)
                models.append(model)
                added = true
            }
        }

        var removed: Set<UUID> = []
        for (id, base) in shadows where !seen.contains(id) {
            shadows[id] = nil
            if let model = models.first(where: { $0.id == id }),
               table.changes(from: base.values, to: table.encode(model)).isEmpty {
                removed.insert(id)
            }
        }
        return (removed, added)
    }

    private static func valuation(from row: SyncRow) -> WatchValuation? {
        guard let id = row["id"]?.uuid,
              let watchID = row["watch_id"]?.uuid,
              let valuedAt = SyncDate.date(row["valued_at"]),
              let cents = SyncColumnKind.scaled(2).fromWire(row["estimated_value"] ?? .null).int else { return nil }
        return WatchValuation(
            id: id,
            watchID: watchID,
            valuedAt: valuedAt,
            estimatedValueCents: cents,
            currency: row["currency"]?.string ?? CurrencyMath.usd,
            source: row["source"]?.string ?? "sample",
            isSample: row["is_sample"]?.bool ?? true,
            createdAt: SyncDate.date(row["created_at"]) ?? valuedAt
        )
    }

    // MARK: - Profile and settings

    private static func applyProfile(_ row: SyncRow?, to store: inout LocalStore) {
        guard let row else { return }
        store.sync.profile = applySingle(
            row,
            table: SyncTables.profile,
            model: &store.profile,
            base: store.sync.profile,
            defaults: LocalStore.fresh().profile
        )
        LocalStoreMutations.refreshAuthorName(in: &store)
    }

    private static func applySettings(_ row: SyncRow?, to store: inout LocalStore) {
        guard let row else { return }
        store.sync.settings = applySingle(
            row,
            table: SyncTables.settings,
            model: &store.syncedSettings,
            base: store.sync.settings,
            defaults: LocalStore.fresh().syncedSettings
        )
    }

    /// Sign-up creates these rows, so the first sync always finds one. An untouched row
    /// (`created_at == updated_at`) belongs to a new account and yields to what the collector
    /// typed in onboarding. An edited row belongs to a returning collector and wins.
    private static func applySingle<Model>(
        _ row: SyncRow,
        table: SyncTable<Model>,
        model: inout Model,
        base: SyncShadow?,
        defaults: Model
    ) -> SyncShadow {
        let remote = table.shadow(fromWire: row)
        let isReturning = base == nil && row["created_at"] != row["updated_at"]
        table.apply(
            merge(
                base: base?.values ?? table.encode(defaults),
                local: table.encode(model),
                remote: remote.values,
                remoteWinsTies: isReturning
            ),
            to: &model
        )
        return remote
    }

    // MARK: - Pending changes

    static func pending(in store: LocalStore) -> SyncPending {
        var result = SyncPending()
        if !store.holdsDemoCollection {
            let watches = difference(store.watches, store.sync.watches, SyncTables.watches)
            result.deletedWatches = watches.deleted
            result.newWatches = watches.new
            result.editedWatches = watches.edited
            result.valuations = Set(store.valuations.map(\.id)).subtracting(store.sync.valuations)
            let wears = difference(store.wearLogs, store.sync.wearLogs, SyncTables.wearLogs)
            result.deletedWearLogs = wears.deleted
            result.newWearLogs = wears.new
            result.editedWearLogs = wears.edited
        }
        let wishlist = difference(store.wishlist, store.sync.wishlist, SyncTables.wishlist)
        result.deletedWishlist = wishlist.deleted
        result.newWishlist = wishlist.new
        result.editedWishlist = wishlist.edited
        result.wishlistOrder = wishlistOrder(in: store)
        if let base = store.sync.profile {
            result.profile = SyncTables.profile.changes(
                from: base.values,
                to: SyncTables.profile.encode(store.profile)
            )
        }
        if let base = store.sync.settings {
            result.settings = SyncTables.settings.changes(
                from: base.values,
                to: SyncTables.settings.encode(store.syncedSettings)
            )
        }
        return result
    }

    private static func difference<Model: Identifiable>(
        _ models: [Model],
        _ shadows: [UUID: SyncShadow],
        _ table: SyncTable<Model>
    ) -> (deleted: Set<UUID>, new: Set<UUID>, edited: [UUID: SyncRow]) where Model.ID == UUID {
        let ids = Set(models.map(\.id))
        var edited: [UUID: SyncRow] = [:]
        for model in models {
            guard let base = shadows[model.id] else { continue }
            let changes = table.changes(from: base.values, to: table.encode(model))
            if !changes.isEmpty { edited[model.id] = changes }
        }
        return (Set(shadows.keys).subtracting(ids), ids.subtracting(shadows.keys), edited)
    }

    /// `nil` when the server already sorts the list this way. Gaps in rank are fine; ties are not.
    static func wishlistOrder(in store: LocalStore) -> [UUID]? {
        let ids = LocalStoreMutations.rankedWishlist(store.wishlist).map(\.id).filter { store.sync.wishlist[$0] != nil }
        let ranks = ids.map { store.sync.wishlist[$0]?.values["rank"]?.int ?? 0 }
        return zip(ranks, ranks.dropFirst()).allSatisfy(<) ? nil : ids
    }

    // MARK: - Accounts

    enum Binding: Equatable {
        case ready
        /// An Apple account owns this data and is signed out. Nothing uploads to another account.
        case paused
    }

    static func bind(_ store: inout LocalStore, to userID: UUID, isAnonymous: Bool) -> Binding {
        guard let owner = store.sync.ownerID, owner != userID else {
            store.sync.ownerID = userID
            store.sync.ownerIsAnonymous = isAnonymous
            return .ready
        }
        if store.sync.ownerIsAnonymous {
            // Guest data moves to the account the guest signs in to.
            store.sync.forgetAll()
        } else if isAnonymous {
            return .paused
        } else {
            var next = LocalStore.fresh()
            next.onboarding = store.onboarding
            next.entitlementState = store.entitlementState
            next.preferences.signedInWithApple = store.preferences.signedInWithApple
            LocalStoreMutations.seedFeedIfNeeded(in: &next)
            store = next
        }
        store.sync.ownerID = userID
        store.sync.ownerIsAnonymous = isAnonymous
        return .ready
    }

    /// Row ids are unique across accounts, and a guest's rows stay behind under the old account.
    static func reassignWatch(_ id: UUID, in store: inout LocalStore) {
        guard let index = store.watches.firstIndex(where: { $0.id == id }) else { return }
        let newID = UUID()
        store.watches[index].id = newID
        for index in store.valuations.indices where store.valuations[index].watchID == id {
            store.valuations[index].id = UUID()
            store.valuations[index].watchID = newID
        }
        for index in store.wearLogs.indices where store.wearLogs[index].watchID == id {
            store.wearLogs[index].watchID = newID
            store.wearLogs[index].id = UUID()
        }
        for index in store.feedPosts.indices where store.feedPosts[index].watchID == id {
            store.feedPosts[index].watchID = newID
        }
    }

    static func reassignWearLog(_ id: UUID, in store: inout LocalStore) {
        guard let index = store.wearLogs.firstIndex(where: { $0.id == id }) else { return }
        store.wearLogs[index].id = UUID()
    }

    static func reassignWishlistItem(_ id: UUID, in store: inout LocalStore) {
        guard let index = store.wishlist.firstIndex(where: { $0.id == id }) else { return }
        let newID = UUID()
        store.wishlist[index].id = newID
        for index in store.feedPosts.indices where store.feedPosts[index].wishlistItemID == id {
            store.feedPosts[index].wishlistItemID = newID
        }
    }
}
