import UIKit

protocol CloudSyncRemote: Sendable {
    func fetchAll(_ table: String) async throws -> [SyncRow]
    func fetchOne(_ table: String, key: String, id: UUID) async throws -> SyncRow?
    func insert(_ table: String, rows: [SyncRow], ignoringDuplicates: Bool) async throws -> [SyncRow]
    /// `nil` when the row changed since `version` or is gone.
    func update(_ table: String, key: String, id: UUID, version: String, changes: SyncRow) async throws -> SyncRow?
    /// `false` when the row changed since `version` or is gone.
    func delete(_ table: String, id: UUID, version: String) async throws -> Bool
    func reorderWishlist(_ ids: [UUID]) async throws
    func uploadPhoto(_ data: Data, bucket: String, path: String) async throws
    func downloadPhoto(bucket: String, path: String) async throws -> Data
    func removePhoto(bucket: String, path: String) async throws
}

/// The on-device store that the UI reads. Writes land here first and never wait for the network.
protocol CloudSyncCache: AnyObject {
    var syncStore: LocalStore { get }
    var onLocalChange: (() -> Void)? { get set }
    func applySync(_ change: (inout LocalStore) -> Void)
    func photoData(path: String) -> Data?
    func storeSyncedPhoto(_ data: Data, path: String) throws
}

struct CloudSyncAccount: Equatable, Sendable {
    var userID: UUID
    var isAnonymous: Bool
}

@MainActor
final class CloudSync {
    enum Outcome: Equatable {
        case synced
        /// The server refused some rows. They stay on this device and upload when it accepts them.
        case partial(rejected: Int)
        case paused
        case offline
    }

    private static let maxRounds = 4
    private static let maxRetryDelay: TimeInterval = 300

    private let cache: CloudSyncCache
    private let remote: CloudSyncRemote
    private let account: () async -> CloudSyncAccount?
    private let debounce: TimeInterval
    /// Runs after a sync changes local data.
    var onChange: (() -> Void)?
    var onPhotosDownloaded: (() -> Void)?
    var onEvent: ((String, [String: String]) -> Void)?

    private var running: Task<Outcome, Never>?
    private var scheduled: Task<Void, Never>?
    private var isStopped = false
    private var changedDuringRun = false
    private var retryDelay: TimeInterval = 5
    /// Rows the server refused. The same rows wait for the next launch or foreground.
    private var refused: SyncPending?
    private var observers: [NSObjectProtocol] = []

    init(
        cache: CloudSyncCache,
        remote: CloudSyncRemote,
        debounce: TimeInterval = 1,
        account: @escaping () async -> CloudSyncAccount?
    ) {
        self.cache = cache
        self.remote = remote
        self.debounce = debounce
        self.account = account
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
    }

    func start() {
        cache.onLocalChange = { [weak self] in
            Task { @MainActor in self?.localChange() }
        }
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in await self?.sync() }
            },
            center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in await self?.finishInBackground() }
            }
        ]
        Task { await sync() }
    }

    /// Waits for the running sync to end, so nothing writes to an account during its deletion.
    func stop() async {
        isStopped = true
        scheduled?.cancel()
        _ = await running?.value
    }

    func resume() {
        isStopped = false
        localChange()
    }

    @discardableResult
    func sync() async -> Outcome {
        guard !isStopped else { return .paused }
        if let running { return await running.value }
        scheduled?.cancel()
        changedDuringRun = false
        let task = Task { await run() }
        running = task
        let outcome = await task.value
        running = nil
        switch outcome {
        case .offline:
            schedule(after: retryDelay)
            retryDelay = min(retryDelay * 2, Self.maxRetryDelay)
        case .synced, .partial:
            retryDelay = 5
            let left = SyncMerge.pending(in: cache.syncStore)
            refused = outcome == .synced ? nil : left
            if !left.isEmpty, outcome == .synced || changedDuringRun { schedule(after: debounce) }
        case .paused:
            break
        }
        return outcome
    }

    private func localChange() {
        guard !isStopped else { return }
        guard running == nil else {
            changedDuringRun = true
            return
        }
        let pending = SyncMerge.pending(in: cache.syncStore)
        guard cache.syncStore.sync.ownerID == nil || (!pending.isEmpty && pending != refused) else { return }
        schedule(after: debounce)
    }

    private func schedule(after delay: TimeInterval) {
        guard !isStopped else { return }
        scheduled?.cancel()
        scheduled = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            // `sync` cancels `scheduled`, which is this task.
            self.scheduled = nil
            await self.sync()
        }
    }

    private func finishInBackground() async {
        guard !SyncMerge.pending(in: cache.syncStore).isEmpty else { return }
        var token = UIBackgroundTaskIdentifier.invalid
        token = UIApplication.shared.beginBackgroundTask {
            UIApplication.shared.endBackgroundTask(token)
            token = .invalid
        }
        await sync()
        if token != .invalid { UIApplication.shared.endBackgroundTask(token) }
    }

    // MARK: - One sync

    private struct Session {
        let owner: UUID
        let generation: UUID
        var rejected = 0
        var needsPull = false
        var pushed = 0
        /// Wear-log ids the server refused with a unique conflict. A second refusal reassigns.
        var wearConflicts: Set<UUID> = []
    }

    /// The store was reset, or the owner changed, while a request was in flight.
    private struct StoreReplaced: Error {}

    private func run() async -> Outcome {
        guard let account = await account() else { return .offline }
        var binding = SyncMerge.Binding.ready
        let ownerBefore = cache.syncStore.sync.ownerID
        cache.applySync { binding = SyncMerge.bind(&$0, to: account.userID, isAnonymous: account.isAnonymous) }
        guard binding == .ready else { return .paused }
        if ownerBefore != account.userID { onChange?() }

        var session = Session(owner: account.userID, generation: cache.syncStore.sync.generation)
        do {
            for _ in 0..<Self.maxRounds {
                session.rejected = 0
                session.needsPull = false
                try await pull(session)
                try await push(&session)
                if !session.needsPull { break }
            }
            await downloadPhotos(session)
        } catch is StoreReplaced {
            return .offline
        } catch {
            #if DEBUG
            print("sync failed \(error)")
            #endif
            return .offline
        }
        if session.pushed > 0 || session.rejected > 0 {
            onEvent?("cloud_sync_completed", [
                "pushed": "\(session.pushed)",
                "rejected": "\(session.rejected)"
            ])
        }
        return session.rejected > 0 || session.needsPull ? .partial(rejected: session.rejected) : .synced
    }

    private func write(_ session: Session, _ change: (inout LocalStore) -> Void) throws {
        guard cache.syncStore.sync.generation == session.generation else { throw StoreReplaced() }
        cache.applySync(change)
    }

    private func pull(_ session: Session) async throws {
        var snapshot = SyncRemoteSnapshot()
        snapshot.watches = try await remote.fetchAll("watches")
        snapshot.valuations = try await remote.fetchAll("watch_valuations")
        snapshot.wearLogs = try await remote.fetchAll("wear_logs")
        snapshot.wishlist = try await remote.fetchAll("wishlist_items")
        snapshot.profile = try await remote.fetchOne("profiles", key: "id", id: session.owner)
        snapshot.settings = try await remote.fetchOne("user_settings", key: "user_id", id: session.owner)
        // No `await` below this line: the merge reads the store as the collector left it.
        try write(session) { SyncMerge.apply(snapshot, to: &$0) }
        onChange?()
    }

    private func push(_ session: inout Session) async throws {
        if !cache.syncStore.holdsDemoCollection {
            try await pushRows(
                SyncTables.watches,
                models: \.watches,
                shadows: \.sync.watches,
                createdAt: \.createdAt,
                reassign: SyncMerge.reassignWatch,
                &session
            )
            try await pushValuations(&session)
            try await pushRows(
                SyncTables.wearLogs,
                models: \.wearLogs,
                shadows: \.sync.wearLogs,
                createdAt: \.createdAt,
                reassign: SyncMerge.reassignWearLog,
                canPush: { wear, store in store.sync.watches[wear.watchID] != nil },
                &session
            )
        }
        try await pushRows(
            SyncTables.wishlist,
            models: \.wishlist,
            shadows: \.sync.wishlist,
            createdAt: \.createdAt,
            reassign: SyncMerge.reassignWishlistItem,
            &session
        )
        try await pushWishlistOrder(&session)
        try await pushProfile(&session)
        try await pushSingle(SyncTables.settings, model: \.syncedSettings, shadow: \.sync.settings, &session)
    }

    private func pushRows<Model: Identifiable>(
        _ table: SyncTable<Model>,
        models: WritableKeyPath<LocalStore, [Model]>,
        shadows: WritableKeyPath<LocalStore, [UUID: SyncShadow]>,
        createdAt: KeyPath<Model, Date>,
        reassign: (UUID, inout LocalStore) -> Void,
        canPush: (Model, LocalStore) -> Bool = { _, _ in true },
        _ session: inout Session
    ) async throws where Model.ID == UUID {
        func model(_ id: UUID) -> Model? { cache.syncStore[keyPath: models].first { $0.id == id } }

        // Deletes go first: they free slots under the Free plan's cap.
        for (id, base) in cache.syncStore[keyPath: shadows] where model(id) == nil {
            guard try await remote.delete(table.name, id: id, version: base.version) else {
                session.needsPull = true
                continue
            }
            try write(session) { $0[keyPath: shadows][id] = nil }
            session.pushed += 1
            await removePhotos(table.photoNames(in: base.values), of: table, session)
        }

        let queue = cache.syncStore[keyPath: models]
            .sorted { $0[keyPath: createdAt] < $1[keyPath: createdAt] }
            .map(\.id)
        for id in queue {
            guard let current = model(id) else { continue }
            guard canPush(current, cache.syncStore) else { continue }
            let base = cache.syncStore[keyPath: shadows][id]
            let local = table.encode(current)
            let changes = base.map { table.changes(from: $0.values, to: local) } ?? local
            if changes.isEmpty { continue }
            do {
                var wire = try await wireValues(changes, base: base, table: table, &session)
                if wire.isEmpty { continue }
                let saved: SyncRow?
                if let base {
                    saved = try await remote.update(
                        table.name, key: table.key, id: id, version: base.version, changes: wire
                    )
                } else {
                    wire["id"] = .string(id.uuidString.lowercased())
                    wire["user_id"] = .string(session.owner.uuidString.lowercased())
                    wire["created_at"] = SyncDate.timestamp(current[keyPath: createdAt])
                    saved = try await remote.insert(table.name, rows: [wire], ignoringDuplicates: false).first
                }
                guard let saved else {
                    session.needsPull = true
                    continue
                }
                let shadow = table.shadow(fromWire: saved)
                try write(session) { $0[keyPath: shadows][id] = shadow }
                session.pushed += 1
                if let base {
                    let gone = table.photoNames(in: base.values).subtracting(table.photoNames(in: shadow.values))
                    await removePhotos(gone, of: table, session)
                }
            } catch let error as SupabaseBackendError where error.isRowRejection {
                if table.name == "wear_logs", error.code == "23505" {
                    // Same watch and day already exists, or another account holds this id.
                    if session.wearConflicts.contains(id) {
                        try write(session) { reassign(id, &$0) }
                    } else {
                        session.wearConflicts.insert(id)
                    }
                    session.needsPull = true
                } else if base == nil, error.code == "23505" {
                    // The pull showed no such row, so another account holds this id.
                    try write(session) { reassign(id, &$0) }
                    session.needsPull = true
                } else {
                    session.rejected += 1
                }
            }
        }
    }

    private func pushValuations(_ session: inout Session) async throws {
        let store = cache.syncStore
        let rows = store.valuations.filter {
            !store.sync.valuations.contains($0.id) && store.sync.watches[$0.watchID] != nil
        }
        guard !rows.isEmpty else { return }
        let wire: [SyncRow] = rows.map {
            [
                "id": .string($0.id.uuidString.lowercased()),
                "watch_id": .string($0.watchID.uuidString.lowercased()),
                "valued_at": SyncDate.timestamp($0.valuedAt),
                "estimated_value": .string(MoneyConverter.centsToDollarString($0.estimatedValueCents)),
                "currency": .string($0.currency),
                "source": .string($0.source),
                "is_sample": .bool($0.isSample)
            ]
        }
        do {
            _ = try await remote.insert("watch_valuations", rows: wire, ignoringDuplicates: true)
            try write(session) { $0.sync.valuations.formUnion(rows.map(\.id)) }
            session.pushed += rows.count
        } catch let error as SupabaseBackendError where error.isRowRejection {
            session.rejected += rows.count
        }
    }

    private func pushWishlistOrder(_ session: inout Session) async throws {
        guard let order = SyncMerge.wishlistOrder(in: cache.syncStore) else { return }
        do {
            try await remote.reorderWishlist(order)
            session.pushed += 1
        } catch let error as SupabaseBackendError where error.isRowRejection {
            // Another device added or removed an item. The next round sees it.
        }
        // The call changes `updated_at` on every item, so the shadows are stale.
        session.needsPull = true
    }

    private func pushProfile(_ session: inout Session) async throws {
        do {
            try await pushSingle(SyncTables.profile, model: \.profile, shadow: \.sync.profile, &session)
        } catch let error as SupabaseBackendError where error.isRowRejection {
            let store = cache.syncStore
            guard let confirmed = store.sync.profile?.values["handle"]?.string,
                  confirmed != store.profile.handle else {
                session.rejected += 1
                return
            }
            // Handles are unique on the server. Keep the confirmed one so the other edits still save.
            try write(session) {
                $0.profile.handle = confirmed
                LocalStoreMutations.refreshAuthorName(in: &$0)
            }
            onEvent?("handle_rejected", [:])
            onChange?()
            session.needsPull = true
        }
    }

    private func pushSingle<Model>(
        _ table: SyncTable<Model>,
        model: WritableKeyPath<LocalStore, Model>,
        shadow: WritableKeyPath<LocalStore, SyncShadow?>,
        _ session: inout Session
    ) async throws {
        let store = cache.syncStore
        guard let base = store[keyPath: shadow] else { return }
        let changes = table.changes(from: base.values, to: table.encode(store[keyPath: model]))
        guard !changes.isEmpty else { return }
        let wire = try await wireValues(changes, base: base, table: table, &session)
        if wire.isEmpty { return }
        guard let saved = try await remote.update(
            table.name, key: table.key, id: session.owner, version: base.version, changes: wire
        ) else {
            session.needsPull = true
            return
        }
        let confirmed = table.shadow(fromWire: saved)
        try write(session) { $0[keyPath: shadow] = confirmed }
        session.pushed += 1
        await removePhotos(
            table.photoNames(in: base.values).subtracting(table.photoNames(in: confirmed.values)),
            of: table,
            session
        )
    }

    // MARK: - Photos

    /// Uploads new photos first, so a saved row never names a file the server lacks.
    /// A photo that storage refuses is left out, and the rest of the row still saves.
    private func wireValues<Model>(
        _ changes: SyncRow,
        base: SyncShadow?,
        table: SyncTable<Model>,
        _ session: inout Session
    ) async throws -> SyncRow {
        guard let bucket = table.photoBucket else { return table.toWire(changes, owner: session.owner) }
        var refusedPhotos: Set<String> = []
        for name in table.photoNames(in: changes).subtracting(base.map { table.photoNames(in: $0.values) } ?? []) {
            guard let data = cache.photoData(path: name) else {
                refusedPhotos.insert(name)
                continue
            }
            do {
                try await remote.uploadPhoto(
                    data, bucket: bucket, path: SyncColumnKind.path(name, owner: session.owner)
                )
            } catch let error as SupabaseBackendError where error.isRowRejection {
                refusedPhotos.insert(name)
            }
        }
        session.rejected += refusedPhotos.count
        var kept = table.removingPhotos(refusedPhotos, from: changes)
        if let base, !refusedPhotos.isEmpty { kept = table.changes(from: base.values, to: kept) }
        return table.toWire(kept, owner: session.owner)
    }

    private func removePhotos<Model>(_ names: Set<String>, of table: SyncTable<Model>, _ session: Session) async {
        guard let bucket = table.photoBucket else { return }
        for name in names {
            try? await remote.removePhoto(bucket: bucket, path: SyncColumnKind.path(name, owner: session.owner))
        }
    }

    private func downloadPhotos(_ session: Session) async {
        let store = cache.syncStore
        var wanted: [(bucket: String, name: String)] = []
        for shadow in store.sync.watches.values {
            wanted += SyncTables.watches.photoNames(in: shadow.values).map { ("watch-photos", $0) }
        }
        for shadow in store.sync.wearLogs.values {
            wanted += SyncTables.wearLogs.photoNames(in: shadow.values).map { ("watch-photos", $0) }
        }
        if let profile = store.sync.profile {
            wanted += SyncTables.profile.photoNames(in: profile.values).map { ("avatars", $0) }
        }
        var added = false
        for photo in wanted where cache.photoData(path: photo.name) == nil {
            let path = SyncColumnKind.path(photo.name, owner: session.owner)
            guard let data = try? await remote.downloadPhoto(bucket: photo.bucket, path: path) else { continue }
            guard cache.syncStore.sync.generation == session.generation else { return }
            if (try? cache.storeSyncedPhoto(data, path: photo.name)) != nil { added = true }
        }
        if added { onPhotosDownloaded?() }
    }
}

extension SupabaseBackendError {
    /// The server understood the request and refused this row. A retry of the same row fails again.
    var isRowRejection: Bool {
        [400, 403, 404, 409, 413, 415, 422].contains(statusCode)
    }
}
