import UIKit

final class LocalWatchAppService: SupabaseService {
    static let eventFlushDelay: TimeInterval = 1

    /// Shared by every instance, so a reload always reads the last write.
    private static let writeQueue = DispatchQueue(label: "app.watchcollection.store", qos: .utility)

    private var pendingEventFlush: DispatchWorkItem?
    var onLocalChange: (() -> Void)? {
        get { localChangeHandlers.last }
        set {
            if let newValue { localChangeHandlers.append(newValue) }
        }
    }
    private var localChangeHandlers: [() -> Void] = []
    /// Photo paths are never reused, so an entry only goes stale when its file is deleted.
    private let photos: NSCache<NSString, NSData> = {
        let cache = NSCache<NSString, NSData>()
        cache.totalCostLimit = 40 * 1_024 * 1_024
        return cache
    }()
    private var resignObserver: NSObjectProtocol?
    private let directory: URL
    private let fileURL: URL
    private let photosDirectory: URL
    private var store: LocalStore
    private let logger: EventLogger
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(directory: URL? = nil, resetOnLaunch: Bool = false) {
        let resolved = directory ?? LocalWatchAppService.defaultDirectory()
        self.directory = resolved
        self.fileURL = resolved.appendingPathComponent("store.json")
        self.photosDirectory = resolved.appendingPathComponent("photos", isDirectory: true)
        Self.writeQueue.sync {}
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601

        try? FileManager.default.createDirectory(at: resolved, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: photosDirectory, withIntermediateDirectories: true)

        if resetOnLaunch {
            Self.wipe(directory: resolved)
            try? FileManager.default.createDirectory(at: resolved, withIntermediateDirectories: true)
            try? FileManager.default.createDirectory(at: photosDirectory, withIntermediateDirectories: true)
        }

        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? decoder.decode(LocalStore.self, from: data) {
            self.store = decoded
        } else {
            if FileManager.default.fileExists(atPath: fileURL.path) {
                let backup = resolved.appendingPathComponent("store.corrupt.json")
                try? FileManager.default.removeItem(at: backup)
                try? FileManager.default.moveItem(at: fileURL, to: backup)
            }
            self.store = .fresh()
        }

        self.logger = EventLogger(events: store.events) { _ in }
        LocalStoreMutations.seedFeedIfNeeded(in: &store)
        persist()
        resignObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.flushPendingEvents()
        }
    }

    deinit {
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
        }
    }

    static func defaultDirectory() -> URL {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return root.appendingPathComponent("WatchApp", isDirectory: true)
    }

    static func makeForLaunch() -> LocalWatchAppService {
        let service = LocalWatchAppService(resetOnLaunch: LaunchConfiguration.isUITestMode)
        if LaunchConfiguration.skipOnboarding {
            var snapshot = service.loadSnapshot()
            snapshot.onboarding.completed = true
            snapshot.onboarding.currentStep = .done
            snapshot.onboarding.notificationPromptShown = true
            service.persistOnboarding(snapshot.onboarding, profile: snapshot.profile)
        }
        if LaunchConfiguration.seedsDemoCollection {
            service.seedDemoCollection()
        }
        if let count = LaunchConfiguration.collectionCount {
            service.seedCollection(count: count, plan: LaunchConfiguration.seedsFreePlan ? .free : .standardAnnual)
        }
        return service
    }

    func loadSnapshot() -> AppSnapshot {
        snapshot(from: store)
    }

    func track(_ event: AnalyticsEvent) {
        var stamped = event
        if stamped.userID == nil {
            stamped.userID = store.profile.id
        }
        logger.track(stamped)
        store.events = logger.events
        scheduleEventFlush()
    }

    /// Every write encodes the whole store, so a burst of events shares one write.
    private func scheduleEventFlush() {
        guard pendingEventFlush == nil else { return }
        // Events are not synced data. A sync records one, so telling the syncs about it would start the next sync.
        let flush = DispatchWorkItem { [weak self] in self?.writeStore() }
        pendingEventFlush = flush
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.eventFlushDelay, execute: flush)
    }

    /// Returns once everything is on disk. iOS can end the app right after it resigns active.
    func flushPendingEvents() {
        if pendingEventFlush != nil { writeStore() }
        Self.writeQueue.sync {}
    }

    func persistOnboarding(_ onboarding: OnboardingState, profile: Profile) {
        store.onboarding = onboarding
        store.profile = profile
        persist()
    }

    func identifyWatch(sampleID: String) async -> WatchIdentificationResult {
        try? await Task.sleep(nanoseconds: LaunchConfiguration.identificationDelayNanoseconds)
        let result = PlaceholderWatchIdentifier.identify(sampleID: sampleID)
        // This method runs off the main thread; the event flush runs on it.
        await MainActor.run { trackIdentification(result) }
        return result
    }

    private func trackIdentification(_ result: WatchIdentificationResult) {
        track(
            AnalyticsEvent(
                name: "watch_identified",
                properties: [
                    "brand": result.brand,
                    "reference": result.referenceNumber,
                    "confidence": String(format: "%.2f", result.confidence),
                    "source": "sample"
                ]
            )
        )
    }

    func savePhoto(_ data: Data, watchID: UUID) throws -> String {
        let filename = "\(watchID.uuidString).jpg"
        let url = photosDirectory.appendingPathComponent(filename)
        try data.write(to: url, options: .atomic)
        photos.setObject(data as NSData, forKey: filename as NSString, cost: data.count)
        return filename
    }

    func saveFeedPhoto(_ data: Data) throws -> String {
        let prepared = (try? FeedMedia.prepareForUpload(data)) ?? PreparedFeedPhoto(data: data, contentType: "image/jpeg")
        return try savePhoto(prepared.data, watchID: UUID())
    }

    func addWatch(_ draft: WatchDraft) throws -> Watch {
        let watch = try LocalStoreMutations.insertWatch(from: draft, into: &store)
        persist()
        track(
            AnalyticsEvent(
                name: "watch_added",
                properties: [
                    "brand": watch.brand ?? "",
                    "status": watch.identificationStatus.rawValue
                ]
            )
        )
        track(AnalyticsEvent(name: "core_action", properties: ["action": "watch_added"]))
        return watch
    }

    /// Replace one watch's valuation series with a market curve. Local writes stay first.
    func replaceValuations(_ valuations: [WatchValuation]) {
        guard let watchID = valuations.first?.watchID else { return }
        store.valuations.removeAll { $0.watchID == watchID }
        store.valuations.append(contentsOf: valuations)
        persist()
    }

    func updateWatch(_ watch: Watch) throws {
        guard let index = store.watches.firstIndex(where: { $0.id == watch.id }) else {
            throw LocalStoreError.watchNotFound
        }
        var updated = watch
        updated.updatedAt = Date()
        store.watches[index] = updated
        persist()
        track(
            AnalyticsEvent(
                name: "watch_updated",
                properties: ["brand": updated.brand ?? ""]
            )
        )
    }

    func deleteWatch(id: UUID) throws {
        LocalStoreMutations.deleteWatch(id: id, from: &store)
        persist()
        track(AnalyticsEvent(name: "watch_deleted", properties: ["watch_id": id.uuidString]))
    }

    func logWear(watchID: UUID, on date: Date, note: String?, photoData: Data? = nil) throws -> WearLogEntry {
        let before = store.wearLogs.count
        var photoPath: String?
        if let photoData {
            photoPath = try savePhoto(photoData, watchID: UUID())
        }
        let entry = try LocalStoreMutations.logWear(
            watchID: watchID,
            on: date,
            note: note,
            photoPath: photoPath,
            in: &store
        )
        persist()
        if store.wearLogs.count > before {
            track(
                AnalyticsEvent(
                    name: "wear_logged",
                    properties: [
                        "watch_id": watchID.uuidString,
                        "has_note": entry.note == nil ? "false" : "true",
                        "has_photo": entry.photoPath == nil ? "false" : "true"
                    ]
                )
            )
            track(AnalyticsEvent(name: "core_action", properties: ["action": "wear_logged"]))
        }
        return entry
    }

    func addWishlistItem(_ draft: WishlistDraft) throws -> WishlistItem {
        let item = LocalStoreMutations.addWishlistItem(draft, to: &store)
        persist()
        track(
            AnalyticsEvent(
                name: "wishlist_added",
                properties: [
                    "brand": item.brand ?? "",
                    "source": draft.catalogID == nil ? "custom" : "catalog"
                ]
            )
        )
        return item
    }

    func updateWishlistItem(_ item: WishlistItem) throws {
        try LocalStoreMutations.updateWishlistItem(item, in: &store)
        persist()
        track(AnalyticsEvent(name: "wishlist_updated", properties: ["brand": item.brand ?? ""]))
    }

    func deleteWishlistItem(id: UUID) throws {
        try LocalStoreMutations.deleteWishlistItem(id: id, from: &store)
        persist()
        track(AnalyticsEvent(name: "wishlist_deleted", properties: ["item_id": id.uuidString]))
    }

    func reorderWishlist(ids: [UUID]) throws {
        try LocalStoreMutations.reorderWishlist(ids: ids, in: &store)
        persist()
        track(AnalyticsEvent(name: "wishlist_reordered", properties: ["count": "\(ids.count)"]))
    }

    func moveWishlistItemToCollection(id: UUID, confirmation: MoveToCollectionDraft) throws -> Watch {
        let watch = try LocalStoreMutations.moveWishlistItemToCollection(
            id: id,
            confirmation: confirmation,
            in: &store
        )
        persist()
        track(
            AnalyticsEvent(
                name: "wishlist_moved_to_collection",
                properties: [
                    "brand": watch.brand ?? "",
                    "watch_id": watch.id.uuidString
                ]
            )
        )
        track(
            AnalyticsEvent(
                name: "watch_added",
                properties: [
                    "brand": watch.brand ?? "",
                    "status": watch.identificationStatus.rawValue,
                    "source": "wishlist"
                ]
            )
        )
        track(AnalyticsEvent(name: "core_action", properties: ["action": "wishlist_moved_to_collection"]))
        return watch
    }

    func photoData(path: String) -> Data? {
        if let cached = photos.object(forKey: path as NSString) { return cached as Data }
        let file = photosDirectory.appendingPathComponent(FeedMedia.localFileName(for: path))
        guard let data = try? Data(contentsOf: file) else { return nil }
        photos.setObject(data as NSData, forKey: path as NSString, cost: data.count)
        return data
    }

    /// Leaves `updatedAt` alone. The picture is local, so there is nothing to sync.
    func setPicture(_ picture: WatchPicture, watchID: UUID) {
        guard let index = store.watches.firstIndex(where: { $0.id == watchID }) else { return }
        store.watches[index].picture = picture
        persist()
    }

    func setPrice(_ estimate: ScanEstimate, watchID: UUID) {
        LocalStoreMutations.setPrice(estimate, watchID: watchID, in: &store)
        persist()
    }

    func startTrial(plan: EntitlementState.Plan, offer: EntitlementState.Offer) {
        store.entitlementState.startTrial(plan: plan, offer: offer)
        persist()
        track(
            AnalyticsEvent(
                name: "trial_started",
                properties: [
                    "plan": plan.rawValue,
                    "offer": offer.rawValue
                ]
            )
        )
        if offer == .rescue {
            track(
                AnalyticsEvent(
                    name: "rescue_offer_claimed",
                    properties: ["plan": plan.rawValue]
                )
            )
        }
    }

    func continueFree() {
        store.entitlementState.continueFree()
        persist()
    }

    func restorePurchases() -> EntitlementState {
        store.entitlementState.restorePurchases()
        persist()
        return store.entitlementState
    }

    func applyEntitlementState(_ state: EntitlementState) {
        store.entitlementState = state
        persist()
    }

    func redeemInvite(inviteeID: UUID) -> InviteGateState {
        let inserted = store.inviteGate.redeem(inviteeID: inviteeID)
        LocalStoreMutations.unlockFeedIfNeeded(in: &store)
        persist()
        if inserted {
            track(
                AnalyticsEvent(
                    name: "referral_sent",
                    properties: ["accepted_count": "\(store.inviteGate.acceptedCount)"]
                )
            )
            if store.inviteGate.isUnlocked {
                track(AnalyticsEvent(name: "feed_unlocked"))
            }
        }
        return store.inviteGate
    }

    func redeemFriendCode(_ code: String) throws -> Referral {
        let referral = try LocalStoreMutations.redeemFriendCode(code, in: &store)
        persist()
        track(
            AnalyticsEvent(
                name: "referral_sent",
                properties: [
                    "accepted_count": "\(store.inviteGate.acceptedCount)",
                    "source": "redeem"
                ]
            )
        )
        if store.inviteGate.isUnlocked {
            track(AnalyticsEvent(name: "feed_unlocked"))
        }
        return referral
    }

    func createFeedPost(_ draft: FeedPostDraft) throws -> FeedPost {
        var photoPath: String?
        if let data = draft.photoData {
            photoPath = try saveFeedPhoto(data)
        }
        let post = try LocalStoreMutations.createFeedPost(draft, photoPath: photoPath, in: &store)
        persist()
        track(
            AnalyticsEvent(
                name: "take_posted",
                properties: [
                    "subject": post.watchID != nil ? "collection" : post.wishlistItemID != nil ? "wishlist" : "none",
                    "rating_tenths": post.ratingTenths.map(String.init) ?? "none",
                    "has_photo": photoPath == nil ? "false" : "true"
                ]
            )
        )
        track(AnalyticsEvent(name: "core_action", properties: ["action": "take_posted"]))
        return post
    }

    func updateFeedPost(id: UUID, with draft: FeedPostDraft) throws -> FeedPost {
        let oldPhoto = store.feedPosts.first { $0.id == id }?.photoPath
        let photoPath = try draft.photoData.map { try saveFeedPhoto($0) } ?? draft.keptPhotoPath
        let post = try LocalStoreMutations.updateFeedPost(id: id, with: draft, photoPath: photoPath, in: &store)
        persist()
        removePhotoIfUnused(oldPhoto)
        track(
            AnalyticsEvent(
                name: "take_updated",
                properties: [
                    "source": "editor",
                    "rating_tenths": post.ratingTenths.map(String.init) ?? "none",
                    "has_photo": post.photoPath == nil ? "false" : "true"
                ]
            )
        )
        return post
    }

    func deleteFeedPost(id: UUID) throws {
        let post = try LocalStoreMutations.deleteFeedPost(id: id, in: &store)
        persist()
        removePhotoIfUnused(post.photoPath)
        track(AnalyticsEvent(name: "take_deleted", properties: ["post_id": id.uuidString]))
    }

    /// A post and its wear share one photo file, so the file goes only when neither needs it.
    private func removePhotoIfUnused(_ path: String?) {
        guard let path,
              store.profile.avatarURL != path,
              !store.feedPosts.contains(where: { $0.photoPath == path }),
              !store.wearLogs.contains(where: { $0.photoPath == path }),
              !store.watches.contains(where: { $0.photoPaths.contains(path) }) else { return }
        try? FileManager.default.removeItem(at: photosDirectory.appendingPathComponent(path))
        photos.removeObject(forKey: path as NSString)
    }

    func setFollowing(_ collectorID: UUID, _ isFollowing: Bool) throws {
        try LocalStoreMutations.setFollowing(collectorID, isFollowing, in: &store)
        persist()
        track(
            AnalyticsEvent(
                name: isFollowing ? "collector_followed" : "collector_unfollowed",
                properties: ["collector_id": collectorID.uuidString]
            )
        )
    }

    func simulateNewFollower() -> MessageCollector? {
        let actor = LocalStoreMutations.simulateNewFollower(in: &store)
        persist()
        track(AnalyticsEvent(name: "tester_new_follower", properties: ["added": actor == nil ? "false" : "true"]))
        return actor
    }

    func postWear(entryID: UUID) throws -> FeedPost {
        let before = store.feedPosts.count
        let post = try LocalStoreMutations.postWear(entryID: entryID, in: &store)
        persist()
        let isNew = store.feedPosts.count > before
        track(
            AnalyticsEvent(
                name: isNew ? "take_posted" : "take_updated",
                properties: [
                    "source": "wear",
                    "rating_tenths": "none",
                    "has_photo": post.photoPath == nil ? "false" : "true"
                ]
            )
        )
        if isNew {
            track(AnalyticsEvent(name: "core_action", properties: ["action": "take_posted"]))
        }
        return post
    }

    func toggleLike(postID: UUID) throws -> FeedPost {
        let post = try LocalStoreMutations.toggleLike(postID: postID, in: &store)
        persist()
        track(
            AnalyticsEvent(
                name: "feed_post_liked",
                properties: [
                    "post_id": postID.uuidString,
                    "liked": post.likedByMe ? "true" : "false"
                ]
            )
        )
        return post
    }

    func addComment(postID: UUID, replyingTo replyID: UUID?, body: String) throws -> FeedComment {
        let comment = try LocalStoreMutations.addComment(
            postID: postID,
            replyingTo: replyID,
            body: body,
            in: &store
        )
        persist()
        track(
            AnalyticsEvent(
                name: "comment_posted",
                properties: [
                    "post_id": postID.uuidString,
                    "is_reply": comment.parentID == nil ? "false" : "true",
                    "mention_count": "\(Mentions.matches(in: comment.body).count)"
                ]
            )
        )
        return comment
    }

    func toggleCommentLike(commentID: UUID) throws -> FeedComment {
        let comment = try LocalStoreMutations.toggleCommentLike(commentID: commentID, in: &store)
        persist()
        track(
            AnalyticsEvent(
                name: "comment_liked",
                properties: [
                    "comment_id": commentID.uuidString,
                    "liked": comment.likedByMe ? "true" : "false"
                ]
            )
        )
        return comment
    }

    func deleteComment(commentID: UUID) throws {
        try LocalStoreMutations.deleteComment(commentID: commentID, in: &store)
        persist()
        track(AnalyticsEvent(name: "comment_deleted", properties: ["comment_id": commentID.uuidString]))
    }

    func markNotificationsRead() {
        LocalStoreMutations.markNotificationsRead(in: &store)
        persist()
    }

    func simulateFeedActivity() -> [FeedNotification] {
        let created = LocalStoreMutations.simulateFeedActivity(in: &store)
        persist()
        track(AnalyticsEvent(name: "tester_feed_activity", properties: ["count": "\(created.count)"]))
        return created
    }

    func reportContent(_ target: ReportTarget, reason: String, details: String?) throws -> ContentReport {
        let report = try LocalStoreMutations.reportContent(
            target,
            reason: reason,
            details: details,
            in: &store
        )
        persist()
        track(
            AnalyticsEvent(
                name: "content_reported",
                properties: [
                    "target_type": target.type.rawValue,
                    "reason": reason
                ]
            )
        )
        return report
    }

    func blockUser(blockedID: UUID, displayName: String, handle: String) throws -> BlockedUser {
        let blocked = try LocalStoreMutations.blockUser(
            blockedID: blockedID,
            displayName: displayName,
            handle: handle,
            in: &store
        )
        persist()
        track(
            AnalyticsEvent(
                name: "user_blocked",
                properties: ["blocked_id": blockedID.uuidString]
            )
        )
        return blocked
    }

    func unblockUser(blockedID: UUID) throws {
        try LocalStoreMutations.unblockUser(blockedID: blockedID, in: &store)
        persist()
        track(
            AnalyticsEvent(
                name: "user_unblocked",
                properties: ["blocked_id": blockedID.uuidString]
            )
        )
    }

    func setAvatar(_ jpeg: Data?) throws {
        let oldPath = store.profile.avatarURL
        store.profile.avatarURL = try jpeg.map { try savePhoto($0, watchID: UUID()) }
        store.profile.updatedAt = Date()
        persist()
        removePhotoIfUnused(oldPath)
        track(AnalyticsEvent(name: jpeg == nil ? "avatar_removed" : "avatar_updated"))
    }

    func updateProfile(displayName: String, handle: String, bio: String?) {
        LocalStoreMutations.updateProfile(displayName: displayName, handle: handle, bio: bio, in: &store)
        persist()
        track(AnalyticsEvent(name: "profile_updated"))
    }

    func setShowsCollectionValue(_ isShown: Bool) {
        store.profile.showCollectionValue = isShown
        store.profile.updatedAt = Date()
        persist()
        track(AnalyticsEvent(name: "collection_value_visibility_changed", properties: ["shown": isShown ? "true" : "false"]))
    }

    func setDailyWearReminder(_ enabled: Bool) {
        store.dailyWearReminderEnabled = enabled
        persist()
        track(
            AnalyticsEvent(
                name: "notification_preference_changed",
                properties: ["daily_wear_reminder": enabled ? "true" : "false"]
            )
        )
    }

    func updatePreferences(_ preferences: CollectorPreferences) {
        store.preferences = preferences
        persist()
        track(
            AnalyticsEvent(
                name: "preferences_updated",
                properties: [
                    "haptics": preferences.hapticsEnabled ? "true" : "false",
                    "currency": preferences.currencyCode,
                    "appearance": preferences.appearance.rawValue,
                    "apple": preferences.signedInWithApple ? "true" : "false",
                    "google": preferences.signedInWithGoogle ? "true" : "false"
                ]
            )
        )
    }

    func setTesterFeedProgress(_ count: Int) {
        LocalStoreMutations.setFeedProgress(count, in: &store)
        persist()
        track(
            AnalyticsEvent(
                name: "tester_feed_state",
                properties: ["accepted_count": "\(store.inviteGate.acceptedCount)"]
            )
        )
        if store.isFeedUnlocked {
            track(AnalyticsEvent(name: "feed_unlocked"))
        }
    }

    func setTesterPlan(_ plan: EntitlementState.Plan, offer: EntitlementState.Offer) {
        LocalStoreMutations.setPlan(plan, offer: offer, in: &store)
        persist()
        track(
            AnalyticsEvent(
                name: "tester_tier_changed",
                properties: [
                    "plan": plan.rawValue,
                    "offer": offer.rawValue
                ]
            )
        )
    }

    func deleteAccount() {
        track(AnalyticsEvent(name: "account_deleted"))
        resetForTesting()
    }

    func markNotificationPromptShown() {
        store.onboarding.notificationPromptShown = true
        persist()
    }

    func seedDemoCollection() {
        store.sync.forgetCollection()
        store.watches = []
        store.valuations = []
        store.wearLogs = []
        store.onboarding.completed = true
        store.onboarding.currentStep = .done
        store.onboarding.usedDemoCollection = false
        persist()
        for reference in SampleWatchCatalog.demoCollectionReferences {
            addSample(reference)
        }
        store.onboarding.usedDemoCollection = true
        persist()
    }

    /// Test-only seed past the paid caps. Repeats the catalog after 14 watches.
    func seedCollection(count: Int, plan: EntitlementState.Plan = .standardAnnual) {
        LocalStoreMutations.setPlan(plan, offer: .listPrice, in: &store)
        let catalog = SampleWatchCatalog.all
        for index in 0..<count {
            addSample(catalog[index % catalog.count])
        }
    }

    private func addSample(_ reference: SampleWatchReference) {
        let result = reference.identification(confidence: reference.sampleConfidence)
        let draft = WatchDraft(
            brand: result.brand,
            model: result.model,
            reference: result.referenceNumber,
            costCents: reference.estimatedMarketValueCents.map { max(0, $0 - 35_000) },
            identificationStatus: .identified,
            identificationConfidence: result.confidence,
            artworkStyle: result.artworkStyle,
            photoPath: nil,
            estimatedMarketValueCents: result.estimatedMarketValueCents,
            historicalSeries: result.historicalSeries
        )
        _ = try? addWatch(draft)
    }

    func resetForTesting() {
        Self.wipe(directory: directory)
        photos.removeAllObjects()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: photosDirectory, withIntermediateDirectories: true)
        store = .fresh()
        LocalStoreMutations.seedFeedIfNeeded(in: &store)
        logger.replace([])
        persist()
    }

    private func persist() {
        writeStore()
        localChangeHandlers.forEach { $0() }
    }

    private func writeStore() {
        pendingEventFlush?.cancel()
        pendingEventFlush = nil
        store.events = logger.events.isEmpty ? store.events : logger.events
        logger.replace(store.events)
        Self.writeQueue.async { [store, encoder, fileURL] in
            do {
                try encoder.encode(store).write(to: fileURL, options: .atomic)
            } catch {
                #if DEBUG
                print("persist failed \(error)")
                #endif
            }
        }
    }

    private static func wipe(directory: URL) {
        // A queued write would put the deleted account back.
        writeQueue.sync {}
        try? FileManager.default.removeItem(at: directory)
    }
}

extension LocalWatchAppService: CloudSyncCache {
    var syncStore: LocalStore { store }

    func applySync(_ change: (inout LocalStore) -> Void) {
        change(&store)
        writeStore()
    }

    func storeSyncedPhoto(_ data: Data, path: String) throws {
        try data.write(
            to: photosDirectory.appendingPathComponent(FeedMedia.localFileName(for: path)),
            options: .atomic
        )
        photos.setObject(data as NSData, forKey: path as NSString, cost: data.count)
    }
}

extension LocalWatchAppService: FeedSyncCache {
    func preparedFeedPhoto(path: String) throws -> PreparedFeedPhoto? {
        guard let data = photoData(path: path) else { return nil }
        return try FeedMedia.prepareForUpload(data)
    }
}
