import UIKit

protocol FeedSyncCache: CloudSyncCache {
    func preparedFeedPhoto(path: String) throws -> PreparedFeedPhoto?
}

@MainActor
final class FeedSync {
    enum Outcome: Equatable {
        case synced
        case offline
        case paused
    }

    private static let maxRetryDelay: TimeInterval = 300
    private static let staleAfter: TimeInterval = 30

    private let cache: FeedSyncCache
    private let remote: FeedSyncRemote
    private let account: () async -> CloudSyncAccount?
    private let debounce: TimeInterval
    var onChange: (() -> Void)?
    var onPhotosDownloaded: (() -> Void)?
    var onEvent: ((String, [String: String]) -> Void)?

    private var running: Task<Outcome, Never>?
    private var scheduled: Task<Void, Never>?
    private var isStopped = false
    private var changedDuringRun = false
    private var retryDelay: TimeInterval = 5
    private var lastSynced: Date?
    private var observers: [NSObjectProtocol] = []

    init(
        cache: FeedSyncCache,
        remote: FeedSyncRemote,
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
            }
        ]
        Task { await sync() }
    }

    func stop() async {
        isStopped = true
        scheduled?.cancel()
        _ = await running?.value
    }

    func resume() {
        isStopped = false
        schedule(after: debounce)
    }

    /// Opening the Feed asks for new posts, at most once every 30 seconds.
    func syncIfStale() async {
        if let lastSynced, Date().timeIntervalSince(lastSynced) < Self.staleAfter { return }
        await sync()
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
        case .synced:
            retryDelay = 5
            lastSynced = Date()
            if changedDuringRun { schedule(after: debounce) }
        case .paused:
            break
        }
        return outcome
    }

    private func localChange() {
        if running == nil {
            schedule(after: debounce)
        } else {
            changedDuringRun = true
        }
    }

    private func schedule(after delay: TimeInterval) {
        guard !isStopped else { return }
        scheduled?.cancel()
        scheduled = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            self.scheduled = nil
            await self.sync()
        }
    }

    private func run() async -> Outcome {
        guard let account = await account() else { return .offline }
        cache.applySync { FeedIdentity.adopt(account.userID, in: &$0) }
        do {
            try await pushRedemptions()
            try await pushBlocks()
            try await pushReports()
            try await pushPosts(owner: account.userID)
            try await pushLikes()
            try await pushComments()
            try await pushFollows()
            try await pull()
            await downloadPhotos()
        } catch {
            #if DEBUG
            print("feed sync failed \(error)")
            #endif
            return .offline
        }
        onEvent?("feed_sync_completed", [:])
        onChange?()
        return .synced
    }

    private func pull() async throws {
        let gate = try await remote.fetchInviteGate()
        let forYou = try await remote.fetchFeed(section: "for_you", limit: 50)
        var posts = forYou
        if gate.feedUnlocked {
            let following = try await remote.fetchFeed(section: "following", limit: 50)
            let seen = Set(posts.map(\.id))
            posts.append(contentsOf: following.filter { !seen.contains($0.id) })
        }
        let comments = try await remote.fetchComments(postIDs: posts.map(\.id))
        let blocks = try await remote.fetchBlocks()
        let follows = try await remote.fetchFollowing()
        cache.applySync { store in
            FeedMerge.applyGate(gate, to: &store)
            FeedMerge.applyFeed(posts, to: &store)
            FeedMerge.applyComments(comments, to: &store)
            applyBlocks(blocks, to: &store)
            applyFollows(follows, to: &store)
        }
    }

    private func pushRedemptions() async throws {
        let pending = cache.syncStore.inviteGate.redeemedFriendCodes.filter {
            !cache.syncStore.feedSync.confirmedRedeemedCodes.contains($0)
        }
        for code in pending {
            do {
                _ = try await remote.redeemInviteCode(code)
                cache.applySync { $0.feedSync.confirmedRedeemedCodes.insert(code) }
            } catch let error as SupabaseBackendError where error.isRowRejection || error.code == "P0001" || error.code == "P0002" {
                cache.applySync { store in
                    store.inviteGate.redeemedFriendCodes.removeAll { $0 == code }
                    store.referrals.removeAll { InviteGateState.normalizedCode($0.inviteCode) == code && $0.inviterID != store.profile.id }
                }
            }
        }
    }

    private func pushPosts(owner: UUID) async throws {
        let store = cache.syncStore
        let mine = store.feedPosts.filter { $0.authorID == store.profile.id }
        let remoteIDs = store.feedSync.confirmedPostIDs

        for post in mine where !remoteIDs.contains(post.id) {
            let photoPath = try await uploadPhotoIfNeeded(post)
            if let wear = store.wearLogs.first(where: { $0.feedPostID == post.id }), !store.isFeedUnlocked {
                let wearID = try await remote.logWear(
                    watchID: wear.watchID,
                    wornOn: wear.wornOn,
                    note: wear.note,
                    photoPath: photoPath
                )
                let published = try await remote.postWearToFeed(wearLogID: wearID)
                cache.applySync { next in
                    if let index = next.feedPosts.firstIndex(where: { $0.id == post.id }) {
                        next.feedPosts[index].id = published.id
                        next.feedPosts[index].photoPath = published.photoPath ?? photoPath ?? next.feedPosts[index].photoPath
                    }
                    if let wearIndex = next.wearLogs.firstIndex(where: { $0.id == wear.id }) {
                        next.wearLogs[wearIndex].feedPostID = published.id
                    }
                    next.feedSync.confirmedPostIDs.insert(published.id)
                    if let photoPath { next.feedSync.uploadedPhotoPaths[published.id] = photoPath }
                }
                continue
            }
            _ = try await remote.insertFeedPost(post, photoPath: photoPath)
            cache.applySync {
                $0.feedSync.confirmedPostIDs.insert(post.id)
                if let photoPath { $0.feedSync.uploadedPhotoPaths[post.id] = photoPath }
            }
        }

        for post in mine where remoteIDs.contains(post.id) {
            let photoPath = try await uploadPhotoIfNeeded(post) ?? cache.syncStore.feedSync.uploadedPhotoPaths[post.id] ?? post.photoPath
            try await remote.updateFeedPost(post, photoPath: photoPath)
            if let photoPath {
                cache.applySync { $0.feedSync.uploadedPhotoPaths[post.id] = photoPath }
            }
        }

        let localIDs = Set(mine.map(\.id))
        for id in remoteIDs.subtracting(localIDs) where !FeedMerge.seedPostIDs.contains(id) {
            try await remote.deleteFeedPost(id: id)
            cache.applySync { $0.feedSync.confirmedPostIDs.remove(id) }
        }
        _ = owner
    }

    private func uploadPhotoIfNeeded(_ post: FeedPost) async throws -> String? {
        guard let path = post.photoPath else { return nil }
        if path.contains("/") { return path }
        if let uploaded = cache.syncStore.feedSync.uploadedPhotoPaths[post.id] { return uploaded }
        guard let prepared = try cache.preparedFeedPhoto(path: path) else { return nil }
        return try await remote.uploadFeedPhoto(prepared)
    }

    private func pushLikes() async throws {
        for post in cache.syncStore.feedPosts {
            let confirmed = cache.syncStore.feedSync.confirmedLikePostIDs.contains(post.id)
            if post.likedByMe != confirmed {
                try await remote.setPostLike(postID: post.id, liked: post.likedByMe)
                cache.applySync {
                    if post.likedByMe {
                        $0.feedSync.confirmedLikePostIDs.insert(post.id)
                    } else {
                        $0.feedSync.confirmedLikePostIDs.remove(post.id)
                    }
                }
            }
        }
        for comment in cache.syncStore.comments {
            let confirmed = cache.syncStore.feedSync.confirmedCommentLikeIDs.contains(comment.id)
            if comment.likedByMe != confirmed, cache.syncStore.feedSync.confirmedCommentIDs.contains(comment.id) {
                try await remote.setCommentLike(commentID: comment.id, liked: comment.likedByMe)
                cache.applySync {
                    if comment.likedByMe {
                        $0.feedSync.confirmedCommentLikeIDs.insert(comment.id)
                    } else {
                        $0.feedSync.confirmedCommentLikeIDs.remove(comment.id)
                    }
                }
            }
        }
    }

    private func pushComments() async throws {
        let store = cache.syncStore
        let mine = store.comments.filter { $0.author.id == store.profile.id }
        for comment in mine where !store.feedSync.confirmedCommentIDs.contains(comment.id) {
            try await remote.insertComment(comment)
            cache.applySync { $0.feedSync.confirmedCommentIDs.insert(comment.id) }
        }
        let localIDs = Set(mine.map(\.id))
        for id in store.feedSync.confirmedCommentIDs.subtracting(localIDs) {
            try await remote.deleteComment(id: id)
            cache.applySync { $0.feedSync.confirmedCommentIDs.remove(id) }
        }
    }

    private func pushReports() async throws {
        for report in cache.syncStore.reports where !cache.syncStore.feedSync.confirmedReportIDs.contains(report.id) {
            try await remote.insertReport(report)
            cache.applySync { $0.feedSync.confirmedReportIDs.insert(report.id) }
        }
    }

    private func pushBlocks() async throws {
        let local = Set(cache.syncStore.blockedUsers.map(\.blockedID))
        let confirmed = cache.syncStore.feedSync.confirmedBlockedIDs
        for block in cache.syncStore.blockedUsers where !confirmed.contains(block.blockedID) {
            try await remote.insertBlock(block)
            cache.applySync { $0.feedSync.confirmedBlockedIDs.insert(block.blockedID) }
        }
        for id in confirmed.subtracting(local) {
            try await remote.deleteBlock(blockedID: id)
            cache.applySync { $0.feedSync.confirmedBlockedIDs.remove(id) }
        }
    }

    private func pushFollows() async throws {
        let seed: Set<UUID> = [FeedSeed.mayaID, FeedSeed.julianID, FeedSeed.elenaID, FeedSeed.noahID]
        let local = Set(
            cache.syncStore.follows
                .filter { $0.followerID == cache.syncStore.profile.id && !seed.contains($0.followeeID) }
                .map(\.followeeID)
        )
        let confirmed = cache.syncStore.feedSync.confirmedFolloweeIDs
        for id in local.subtracting(confirmed) {
            try await remote.setFollowing(followeeID: id, following: true)
            cache.applySync { $0.feedSync.confirmedFolloweeIDs.insert(id) }
        }
        for id in confirmed.subtracting(local) {
            try await remote.setFollowing(followeeID: id, following: false)
            cache.applySync { $0.feedSync.confirmedFolloweeIDs.remove(id) }
        }
    }

    private func downloadPhotos() async {
        var added = false
        for post in cache.syncStore.feedPosts {
            guard let path = post.photoPath, path.contains("/"), cache.photoData(path: path) == nil else { continue }
            guard let data = try? await remote.downloadFeedPhoto(path: path) else { continue }
            if (try? cache.storeSyncedPhoto(data, path: path)) != nil { added = true }
        }
        if added { onPhotosDownloaded?() }
    }

    private func applyBlocks(_ remote: [UserBlock], to store: inout LocalStore) {
        let names = Dictionary(uniqueKeysWithValues: store.blockedUsers.map { ($0.blockedID, $0) })
        store.blockedUsers = remote.map { row in
            names[row.blockedID] ?? BlockedUser(
                blockerID: row.blockerID,
                blockedID: row.blockedID,
                createdAt: row.createdAt,
                displayName: "Collector",
                handle: Profile.defaultHandle
            )
        }
        store.feedSync.confirmedBlockedIDs = Set(remote.map(\.blockedID))
    }

    private func applyFollows(_ remote: [Follow], to store: inout LocalStore) {
        let seed: Set<UUID> = [FeedSeed.mayaID, FeedSeed.julianID, FeedSeed.elenaID, FeedSeed.noahID]
        let kept = store.follows.filter { seed.contains($0.followeeID) || seed.contains($0.followerID) }
        store.follows = kept + remote.filter { $0.followerID == store.profile.id }
        store.feedSync.confirmedFolloweeIDs = Set(remote.filter { $0.followerID == store.profile.id }.map(\.followeeID))
    }
}
