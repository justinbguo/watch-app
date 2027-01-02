import Foundation
import Combine
import Observation
import UIKit

/// Holds in-flight scan pictures, prices, and reports apart from `AppState` so polling updates
/// only redraw the scan views that read them instead of every mounted tab.
@MainActor
@Observable
final class ScanProgressStore {
    var pictures: [String: WatchPicture] = [:]
    var pictureFailures: Set<String> = []
    var prices: [PriceTicket: ScanEstimate] = [:]
    /// Kept in memory only, because eBay's listings may not be saved.
    var reports: [PriceTicket: PriceReport] = [:]
    var pricing: Set<PriceTicket> = []
    var priceIssues: [PriceTicket: ScanPriceIssue] = [:]

    func clear() {
        pictures.removeAll()
        pictureFailures.removeAll()
        prices.removeAll()
        reports.removeAll()
        pricing.removeAll()
        priceIssues.removeAll()
    }
}

@MainActor
final class AppState: ObservableObject {
    @Published var profile: Profile
    @Published var watches: [Watch] { didSet { portfolioCache = PortfolioCache() } }
    @Published var valuations: [WatchValuation] { didSet { portfolioCache = PortfolioCache() } }
    @Published var wishlist: [WishlistItem]
    @Published var wearLogs: [WearLogEntry]
    @Published var feedPosts: [FeedPost]
    @Published var entitlement: Entitlement
    @Published var entitlementState: EntitlementState
    @Published var inviteGate: InviteGateState
    @Published var onboarding: OnboardingState
    @Published var acceptedInviteCount: Int
    @Published var referrals: [Referral]
    @Published var reports: [ContentReport]
    @Published var blockedUsers: [BlockedUser]
    @Published var dailyWearReminderEnabled: Bool
    @Published var preferences: CollectorPreferences
    @Published var comments: [FeedComment]
    @Published var notifications: [FeedNotification]
    @Published var follows: [Follow]
    @Published var paywallPlacement: PaywallPlacement?
    @Published private(set) var scanPaywallContext: ScanPaywallContext?
    /// Read when the paywall closes; cached paid access alone must never resume a rejected lookup.
    private(set) var scanPricePaywallUnlocked = false
    @Published var showNotificationPrompt = false
    @Published var messageThreads: [MessageThread]
    @Published var messagesByThread: [UUID: [DirectMessage]]
    /// Changes when the server's watch list does, so browse and search redraw.
    @Published private(set) var serverWatchCount = 0
    private var serverWatches: ServerWatchStore?
    private var cachedAvatar: (path: String, image: UIImage)?
    private var portfolioCache = PortfolioCache()

    /// Views read these many times per render. A change to watches or valuations clears them.
    private struct PortfolioCache {
        var totals: PortfolioTotals?
        var latest: [UUID: WatchValuation]?
        var series: [PortfolioRange: (day: Date, points: [PortfolioPoint])] = [:]
    }

    /// Reads a saved photo. Every watch picture redraws when this closure is replaced, so only new photo files replace it.
    @Published private(set) var watchPhoto: (String) -> Data?

    let service: SupabaseService
    let messaging: MessagingServing
    let authManager: AuthManager
    let purchases: PurchaseCoordinator
    private let scanner: WatchScanning
    private let polling: ScanPolling
    private let loadScanPicture: @Sendable (String, String) async -> Bool
    private let scanProgress = ScanProgressStore()
    private var pictureRequests: [String: Task<Void, Never>] = [:]
    private var priceRequests: [PriceTicket: Task<Void, Never>] = [:]
    /// Last scan timings, written with feedback on save.
    private(set) var lastScanTimings = ScanTimings()
    @Published var lastPurchaseError: String?
    private var cloudSync: CloudSync?
    private var feedSync: FeedSync?

    init(
        service: SupabaseService,
        messaging: MessagingServing? = nil,
        authManager: AuthManager? = nil,
        purchases: PurchaseCoordinator? = nil,
        scanner: WatchScanning? = nil,
        polling: ScanPolling = ScanPolling(),
        loadScanPicture: @escaping @Sendable (String, String) async -> Bool = { key, url in
            await WatchPictureStore.shared.load(key: key, url: url) != nil
        }
    ) {
        self.service = service
        self.watchPhoto = { service.photoData(path: $0) }
        let authManager = authManager ?? AuthManager.makeDefault()
        self.authManager = authManager
        self.scanner = scanner ?? Self.makeScanner(authManager)
        self.polling = polling
        self.loadScanPicture = loadScanPicture
        self.purchases = purchases ?? PurchaseCoordinator.makeDefault(
            service: service,
            authManager: authManager
        )
        let snapshot = service.loadSnapshot()
        let store = messaging ?? Self.makeMessagingStore(
            currentUserID: snapshot.profile.id,
            authManager: authManager
        )
        self.messaging = store
        self.messageThreads = store.threads()
        self.messagesByThread = Dictionary(
            uniqueKeysWithValues: store.threads().map { ($0.id, store.messages(in: $0.id)) }
        )
        self.profile = snapshot.profile
        self.watches = snapshot.watches
        self.valuations = snapshot.valuations
        self.wishlist = snapshot.wishlist
        self.wearLogs = snapshot.wearLogs
        self.feedPosts = snapshot.feedPosts
        self.entitlement = snapshot.entitlement
        self.entitlementState = snapshot.entitlementState
        self.inviteGate = snapshot.inviteGate
        self.onboarding = snapshot.onboarding
        self.acceptedInviteCount = snapshot.acceptedInviteCount
        self.referrals = snapshot.referrals
        self.reports = snapshot.reports
        self.blockedUsers = snapshot.blockedUsers
        self.dailyWearReminderEnabled = snapshot.dailyWearReminderEnabled
        self.preferences = snapshot.preferences
        self.comments = snapshot.comments
        self.notifications = snapshot.notifications
        self.follows = snapshot.follows
        Haptics.userEnabled = snapshot.preferences.hapticsEnabled
        service.track(AnalyticsEvent(name: "app_opened"))
        refresh()
        store.onChange = { [weak self] in self?.refreshMessaging() }
        store.setBlockedIDs(Set(snapshot.blockedUsers.map(\.blockedID)))
        store.start()
        startCloudSync()
        startPurchases()
        startMarketPricing()
        startServerWatches()
        resumePendingPictures()
        resumeMissingPrices()
    }

    private static func makeMessagingStore(currentUserID: UUID, authManager: AuthManager) -> MessagingServing {
        guard !LaunchConfiguration.isUITestMode,
              let client = authManager.client,
              let configuration = SupabaseConfiguration.current() else {
            return MockMessagingStore(
                currentUserID: currentUserID,
                failsSends: LaunchConfiguration.messagingSendFails
            )
        }
        return LiveMessagingStore(
            currentUserID: currentUserID,
            remote: client,
            realtime: MessagingRealtimeClient(configuration: configuration)
        )
    }

    private static func makeScanner(_ authManager: AuthManager) -> WatchScanning {
        #if DEBUG
        if let fixture = ScanFixture.launched { return fixture }
        #endif
        guard let client = authManager.client else { return DisconnectedWatchScanner() }
        return RemoteWatchScanner(client: client) {
            guard await client.currentSession() == nil else { return }
            _ = await authManager.restoreOrStartAnonymousSession()
            if await client.currentSession() == nil, let error = await authManager.lastSessionError { throw error }
        }
    }

    /// Overlay cached market curves when Supabase is configured. Offline stays on catalog estimates.
    private func startMarketPricing() {
        guard let client = MarketPricingSync.makeDefaultClient() else { return }
        Task { [weak self] in
            await self?.refreshMarketPricing(client: client)
        }
    }

    func refreshMarketPricing(client: MarketPricingReading) async {
        var changed = false
        for watch in watches {
            // Refresh existing valuations only. A saved identification is not consent to price it.
            guard latestValuation(for: watch.id) != nil else { continue }
            // Prices are per reference, so a watch without one keeps the estimate from its scan.
            guard watch.reference?.isEmpty == false else { continue }
            let catalog = WatchCatalog.references.first {
                $0.brand == watch.brand && $0.referenceNumber == watch.reference
            }
            guard let estimate = await client.latestEstimate(
                catalogID: catalog?.id,
                brand: watch.brand,
                model: watch.model,
                reference: watch.reference
            ) else { continue }
            MarketPricingCache.store(estimate)
            if let local = service as? LocalWatchAppService {
                local.replaceValuations(MarketPricingResolver.valuations(for: watch, estimate: estimate))
                changed = true
            }
        }
        for item in wishlist where item.reference?.isEmpty == false {
            let catalog = WatchCatalog.references.first {
                $0.brand == item.brand && $0.referenceNumber == item.reference
            }
            if let estimate = await client.latestEstimate(
                catalogID: catalog?.id,
                brand: item.brand,
                model: item.model,
                reference: item.reference
            ) {
                MarketPricingCache.store(estimate)
                changed = true
            }
        }
        if changed {
            refresh()
        }
        track("market_pricing_refreshed", properties: ["watch_count": "\(watches.count)"])
    }

    private func startServerWatches() {
        #if DEBUG
        if LaunchConfiguration.listsServerWatches {
            WatchCatalog.setServerWatches(ScanFixture.serverWatches())
            serverWatchCount = WatchCatalog.listed.count - WatchCatalog.references.count
        }
        #endif
        guard !LaunchConfiguration.isUITestMode, let client = authManager.client,
              let configuration = SupabaseConfiguration.current() else { return }
        let list = ServerWatchStore(baseURL: configuration.url) { [authManager] offset, limit in
            if await client.currentSession() == nil { _ = await authManager.restoreOrStartAnonymousSession() }
            return try await client.browseModels(offset: offset, limit: limit)
        }
        serverWatches = list
        Task { [weak self] in
            if let saved = await list.saved() { self?.show(saved) }
            await self?.refreshServerWatches()
        }
    }

    /// Runs at launch and when browse or search opens, at most every 10 minutes. Nothing polls.
    func refreshServerWatches() async {
        guard let watches = await serverWatches?.refreshIfOld() else { return }
        show(watches)
        track("server_watches_refreshed", properties: ["count": "\(watches.count)"])
    }

    private func show(_ watches: [SampleWatchReference]) {
        WatchCatalog.setServerWatches(watches)
        serverWatchCount = watches.count
    }

    private func startPurchases() {
        purchases.onEvent = { [weak self] name, properties in
            self?.track(name, properties: properties)
        }
        purchases.entitlements.onEvent = { [weak self] name, properties in
            self?.track(name, properties: properties)
        }
        purchases.entitlements.onChange = { [weak self] in
            self?.refresh()
        }
        purchases.start()
    }

    /// `nil` without a Supabase configuration, so local-only and UI test runs never touch the network.
    private func startCloudSync() {
        guard let client = authManager.client, let cache = service as? CloudSyncCache else { return }
        let sync = CloudSync(cache: cache, remote: client) { [authManager] in
            switch await authManager.restoreOrStartAnonymousSession() {
            case .signedOut: return nil
            case .anonymous(let id): return CloudSyncAccount(userID: id, isAnonymous: true)
            case .authenticated(let id, _): return CloudSyncAccount(userID: id, isAnonymous: false)
            }
        }
        sync.onChange = { [weak self] in self?.refresh() }
        sync.onPhotosDownloaded = { [weak self] in self?.renewWatchPhoto() }
        sync.onEvent = { [weak self] name, properties in self?.track(name, properties: properties) }
        cloudSync = sync
        sync.start()
        startFeedSync(client: client)
    }

    private func startFeedSync(client: SupabaseHTTPClient) {
        guard let cache = service as? FeedSyncCache else { return }
        let sync = FeedSync(cache: cache, remote: client) { [authManager] in
            switch await authManager.restoreOrStartAnonymousSession() {
            case .signedOut: return nil
            case .anonymous(let id): return CloudSyncAccount(userID: id, isAnonymous: true)
            case .authenticated(let id, _): return CloudSyncAccount(userID: id, isAnonymous: false)
            }
        }
        sync.onChange = { [weak self] in self?.refresh() }
        sync.onPhotosDownloaded = { [weak self] in self?.renewWatchPhoto() }
        sync.onEvent = { [weak self] name, properties in self?.track(name, properties: properties) }
        feedSync = sync
        sync.start()
    }

    var isFeedUnlocked: Bool {
        profile.feedUnlockedAt != nil || inviteGate.isUnlocked || entitlementState.grantsPaidAccess
    }

    var unreadMessageCount: Int {
        messageThreads.reduce(0) { $0 + max(0, $1.unreadCount) }
    }

    var messagingUserID: UUID {
        messaging.currentUserID
    }

    func messages(in threadID: UUID) -> [DirectMessage] {
        let resolved = messaging.resolvedThreadID(threadID)
        return messagesByThread[resolved] ?? messaging.messages(in: resolved)
    }

    func thread(id: UUID) -> MessageThread? {
        let resolved = messaging.resolvedThreadID(id)
        return messageThreads.first { $0.id == resolved } ?? messaging.thread(id: resolved)
    }

    func resolvedThreadID(_ id: UUID) -> UUID {
        messaging.resolvedThreadID(id)
    }

    var userProfile: UserProfile {
        UserProfile(
            profile: profile,
            watchCount: watches.count,
            portfolioValueCents: collectionValueCents,
            wearCount: wearLogs.count,
            referralsCount: acceptedInviteCount,
            requiredReferralCount: inviteGate.requiredCount,
            tierName: entitlementState.plan.displayName
        )
    }

    var inviteShareText: String {
        "Join me on TimeBox. Use invite code \(profile.inviteCode) to unlock the collector feed."
    }

    var portfolioTotals: PortfolioTotals {
        if let totals = portfolioCache.totals { return totals }
        let totals = PortfolioAggregator.totals(watches: watches, valuations: valuations)
        portfolioCache.totals = totals
        return totals
    }

    var collectionValueCents: Int {
        portfolioTotals.valueCents
    }

    /// A total of nothing known must not read as $0.
    var lacksAnyValue: Bool {
        guard !watches.isEmpty else { return false }
        let owned = Set(watches.map(\.id))
        return !valuations.contains { owned.contains($0.watchID) }
    }

    var costBasisCents: Int {
        portfolioTotals.costCents
    }

    var profitAndLossCents: Int {
        portfolioTotals.gainLossCents
    }

    var profitAndLossTenthsOfPercent: Int? {
        portfolioTotals.gainLossTenthsOfPercent
    }

    var isDemoCollection: Bool {
        SampleWatchCatalog.isDemoCollection(
            usedDemoCollection: onboarding.usedDemoCollection,
            watches: watches
        )
    }

    var canAddWatch: Bool {
        entitlementState.canAddWatch(
            currentCount: SampleWatchCatalog.ownedWatchCount(
                usedDemoCollection: onboarding.usedDemoCollection,
                watches: watches
            )
        )
    }

    var shouldShowOnboarding: Bool {
        !onboarding.completed
    }

    func latestValuation(for watchID: UUID) -> WatchValuation? {
        if let latest = portfolioCache.latest { return latest[watchID] }
        let latest = PortfolioAggregator.latestByWatch(valuations)
        portfolioCache.latest = latest
        return latest[watchID]
    }

    /// `nil` without a cost or an estimate. The full value is not a gain, and the full cost is not a loss.
    func gainLoss(for watch: Watch) -> (cents: Int, tenthsOfPercent: Int?)? {
        guard let cost = watch.costCents else { return nil }
        guard let value = latestValuation(for: watch.id)?.estimatedValueCents else { return nil }
        return (
            CurrencyMath.gainLossCents(valueCents: value, costCents: cost),
            CurrencyMath.gainLossTenthsOfPercent(valueCents: value, costCents: cost)
        )
    }

    func series(for watchID: UUID) -> [WatchValuation] {
        PortfolioAggregator.series(for: watchID, in: valuations)
    }

    func portfolioSeries(range: PortfolioRange, now: Date = Date()) -> [PortfolioPoint] {
        let day = Calendar.current.startOfDay(for: now)
        if let cached = portfolioCache.series[range], cached.day == day { return cached.points }
        let points = PortfolioAggregator.portfolioSeries(
            watches: watches,
            valuations: valuations,
            range: range,
            now: now
        )
        portfolioCache.series[range] = (day, points)
        return points
    }

    func wearLogs(for watchID: UUID) -> [WearLogEntry] {
        wearLogs
            .filter { $0.watchID == watchID }
            .sorted { $0.wornOn > $1.wornOn }
    }

    private func renewWatchPhoto() {
        watchPhoto = { [service] in service.photoData(path: $0) }
    }

    /// New posts and joined friends arrive on launch, on return to the app, and here.
    func feedOpened() {
        Task { await feedSync?.syncIfStale() }
    }

    func photoData(for path: String) -> Data? {
        service.photoData(path: path)
    }

    func refresh() {
        let snapshot = service.loadSnapshot()
        publish(\.profile, snapshot.profile)
        publish(\.watches, snapshot.watches)
        publish(\.valuations, snapshot.valuations)
        publish(\.wishlist, snapshot.wishlist)
        publish(\.wearLogs, snapshot.wearLogs)
        publish(\.feedPosts, snapshot.feedPosts)
        publish(\.entitlement, snapshot.entitlement)
        publish(\.entitlementState, snapshot.entitlementState)
        publish(\.inviteGate, snapshot.inviteGate)
        publish(\.onboarding, snapshot.onboarding)
        publish(\.acceptedInviteCount, snapshot.acceptedInviteCount)
        publish(\.referrals, snapshot.referrals)
        publish(\.reports, snapshot.reports)
        publish(\.blockedUsers, snapshot.blockedUsers)
        messaging.setBlockedIDs(Set(snapshot.blockedUsers.map(\.blockedID)))
        publish(\.dailyWearReminderEnabled, snapshot.dailyWearReminderEnabled)
        publish(\.preferences, snapshot.preferences)
        publish(\.comments, snapshot.comments)
        publish(\.notifications, snapshot.notifications)
        publish(\.follows, snapshot.follows)
        Haptics.userEnabled = snapshot.preferences.hapticsEnabled
        refreshMessaging()
    }

    func refreshMessaging() {
        publish(\.messageThreads, messaging.threads())
        publish(\.messagesByThread, Dictionary(
            uniqueKeysWithValues: messageThreads.map { ($0.id, messaging.messages(in: $0.id)) }
        ))
    }

    /// Every assignment re-renders all five tabs, so unchanged values are skipped.
    private func publish<Value: Equatable>(_ keyPath: ReferenceWritableKeyPath<AppState, Value>, _ value: Value) {
        if self[keyPath: keyPath] != value { self[keyPath: keyPath] = value }
    }

    @discardableResult
    func openOrCreateThread(for collector: MessageCollector, watchContext: MessageWatchContext?) -> MessageThread {
        let thread = messaging.openOrCreateThread(for: collector, watchContext: watchContext)
        refreshMessaging()
        return thread
    }

    func markThreadRead(_ threadID: UUID) {
        messaging.markThreadRead(threadID)
        refreshMessaging()
    }

    @discardableResult
    func sendMessage(threadID: UUID, body: String) throws -> DirectMessage {
        let message = try messaging.sendMessage(threadID: threadID, body: body, now: Date())
        refreshMessaging()
        track("message_sent", properties: ["thread_id": threadID.uuidString])
        return message
    }

    @discardableResult
    func toggleReaction(threadID: UUID, messageID: UUID, emoji: String) throws -> DirectMessage {
        let message = try messaging.toggleReaction(
            threadID: threadID,
            messageID: messageID,
            emoji: emoji,
            collectorID: messagingUserID
        )
        refreshMessaging()
        track(
            "message_reacted",
            properties: [
                "thread_id": threadID.uuidString,
                "emoji": emoji
            ]
        )
        return message
    }

    func resetMessaging() {
        messaging.reset(currentUserID: profile.id, now: Date())
        refreshMessaging()
    }

    func retryFailedMessages() {
        messaging.retryFailedSends()
        refreshMessaging()
    }

    /// Records an event without publishing: every publish redraws all four mounted tabs.
    func track(_ name: String, properties: [String: String] = [:]) {
        service.track(AnalyticsEvent(name: name, properties: properties))
    }

    func saveOnboarding() {
        service.persistOnboarding(onboarding, profile: profile)
        refresh()
    }

    func recordOnboardingStep(_ step: OnboardingState.Step) {
        onboarding.currentStep = step
        saveOnboarding()
        track("onboarding_step", properties: ["step": step.rawValue])
    }

    func applyAnswers(_ answers: OnboardingAnswers) {
        profile.onboardingWatchCount = answers.watchCount
        profile.favoriteMakers = answers.favoriteMakers.isEmpty
            ? [answers.resolvedFavoriteBrand].compactMap { $0 }
            : answers.favoriteMakers
        if let priceRange = answers.priceRange,
           let match = OnboardingAnswers.priceRanges.first(where: { $0.label == priceRange }) {
            profile.preferredPriceMinCents = match.minCents
            profile.preferredPriceMaxCents = match.maxCents
        }
        onboarding.answers = answers
        saveOnboarding()
    }

    /// A catalog watch the person picked by name. Photos go to `scan`.
    func identify(sampleID: String) async -> WatchIdentificationResult {
        let local = await service.identifyWatch(sampleID: sampleID)
        return await MarketPricingSync.refreshIdentification(
            local,
            client: MarketPricingSync.makeDefaultClient()
        )
    }

    func notePrepareMs(_ ms: Int) { lastScanTimings.prepareMs = ms }

    /// Throws `ScanFailure`. It never answers with a watch the server did not name.
    func scan(_ photo: PreparedWatchPhoto, caseback: PreparedWatchPhoto) async throws -> ScanResponse {
        track("scan_started", properties: [
            "source": photo.source.rawValue,
            "dial_text_count": "\(photo.dialText.count)",
            "has_caseback": "true"
        ])
        let start = ContinuousClock.now
        do {
            let response = try await scanner.scan(
                jpeg: photo.jpeg,
                dialText: photo.dialText,
                casebackJPEG: caseback.jpeg,
                casebackText: caseback.dialText
            )
            let ms = Int(Self.milliseconds(since: start)) ?? 0
            // The photo is the request body, so upload and identify share one round trip.
            lastScanTimings.uploadMs = ms
            lastScanTimings.idMs = ms
            track("watch_identified", properties: [
                "source": "photo",
                "match": response.match.kindName,
                "has_estimate": "\(response.estimate != nil)",
                "has_caseback": "true",
                "duration_ms": "\(ms)",
                "quota_remaining": "\(response.quotaRemaining24h)"
            ])
            return response
        } catch {
            let failure = ScanFailure(error)
            track("scan_failed", properties: ["reason": failure.rawValue, "duration_ms": Self.milliseconds(since: start)])
            throw failure
        }
    }

    /// A better answer, the next question, or both. `nil` when it fails or takes too long, so the caller keeps what it has.
    func followUp(
        _ photo: PreparedWatchPhoto, scanID: String, answers: [ScanQuestionAnswer], back: Data? = nil
    ) async -> ScanResponse? {
        let start = ContinuousClock.now
        let response = await withTaskGroup(of: ScanResponse?.self) { [scanner] group in
            group.addTask {
                try? await scanner.followUp(
                    scanID: scanID, jpeg: photo.jpeg, dialText: photo.dialText, answers: answers, back: back
                )
            }
            group.addTask {
                // A web search and two reads can run in one follow-up.
                try? await Task.sleep(for: .seconds(30))
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
        track("scan_follow_up", properties: [
            "answers": "\(answers.count)",
            "not_sure": "\(answers.last?.answer.isEmpty == true)",
            "has_back_photo": "\(back != nil)",
            "match": response?.match.kindName ?? "failed",
            "has_question": "\(response?.question != nil)",
            "duration_ms": Self.milliseconds(since: start)
        ])
        return response
    }

    /// Best-effort. The server keeps every reference given for a scan, not only the last.
    func recordReference(_ reference: String, source: ReferenceSource, scan: ScanDetails) {
        guard let client = authManager.client else { return }
        Task {
            try? await client.recordScanReference(
                scanID: scan.scanID, reference: reference, source: source, modelID: scan.modelID
            )
        }
    }

    private static func milliseconds(since start: ContinuousClock.Instant) -> String {
        "\(Int((ContinuousClock.now - start) / .milliseconds(1)))"
    }

    /// The newest picture for a scan. Saved watches carry their own copy.
    func picture(for details: ScanDetails) -> WatchPicture {
        guard details.picture.bundledID == nil else { return details.picture }
        return scanProgress.pictures[details.scanID] ?? details.picture
    }

    func pictureState(for details: ScanDetails) -> ScanPictureState {
        if details.picture.bundledID != nil { return .ready }
        if scanProgress.pictureFailures.contains(details.scanID) { return .failed }
        return scanProgress.pictures[details.scanID]?.url == nil ? .generating : .ready
    }

    /// Resolves generation and downloads the image before unlocking scan progression.
    /// Also completes legacy watches that were saved with a pending picture.
    func requestPicture(_ picture: WatchPicture) {
        guard picture.bundledID == nil, let scanID = picture.scanID,
              pictureRequests[scanID] == nil,
              scanProgress.pictures[scanID]?.url == nil else { return }
        scanProgress.pictureFailures.remove(scanID)
        scanProgress.pictures[scanID] = nil
        pictureRequests[scanID] = Task { [weak self, scanner, polling, loadScanPicture] in
            let artwork: ScanArtwork?
            if let key = picture.key, let url = picture.url {
                artwork = .ready(key: key, url: url)
            } else {
                artwork = await polling.result(scanID: scanID, modelID: picture.modelID, scanner: scanner)
            }
            guard let self, !Task.isCancelled else { return }
            defer { if !Task.isCancelled { pictureRequests[scanID] = nil } }
            guard case .ready(let key, let url) = artwork else {
                scanProgress.pictureFailures.insert(scanID)
                track("watch_picture_resolved", properties: ["result": "unavailable", "reason": artwork == nil ? "timeout" : "generation"])
                return
            }
            let loaded = await loadScanPicture(key, url)
            guard !Task.isCancelled else { return }
            guard loaded else {
                scanProgress.pictureFailures.insert(scanID)
                track("watch_picture_resolved", properties: ["result": "unavailable", "reason": "download"])
                return
            }
            var resolved = picture
            resolved.key = key
            resolved.url = url
            scanProgress.pictures[scanID] = resolved
            track("watch_picture_resolved", properties: ["result": "ready"])
            var updatedWatch = false
            for watch in watches where watch.picture?.scanID == scanID && watch.picture?.isPending == true {
                service.setPicture(resolved, watchID: watch.id)
                updatedWatch = true
            }
            if updatedWatch { refresh() }
        }
    }

    /// Picks up pictures that were still being made when the app closed.
    private func resumePendingPictures() {
        let recent = Date().addingTimeInterval(-24 * 60 * 60)
        for watch in watches where watch.createdAt > recent {
            if let picture = watch.picture, picture.isPending { requestPicture(picture) }
        }
    }

    func price(for ticket: PriceTicket) -> ScanEstimate? { scanProgress.prices[ticket] }

    func isPricing(_ ticket: PriceTicket) -> Bool { scanProgress.pricing.contains(ticket) }

    func priceIssue(for ticket: PriceTicket) -> ScanPriceIssue? { scanProgress.priceIssues[ticket] }

    func priceReport(for ticket: PriceTicket) -> PriceReport? { scanProgress.reports[ticket] }

    /// The server answers from its last search when there is one, so this rarely starts a new one.
    func loadPriceReport(_ ticket: PriceTicket) {
        if scanProgress.reports[ticket] == nil { startPriceRequest(ticket) }
    }

    /// An explicit paid search. The scan flow presents its own pending screen.
    func requestPrice(_ ticket: PriceTicket) {
        if scanProgress.prices[ticket] == nil { startPriceRequest(ticket) }
    }

    /// Stops client polling. A request already accepted by the server may finish there.
    func cancelPriceRequest(_ ticket: PriceTicket) {
        priceRequests.removeValue(forKey: ticket)?.cancel()
        scanProgress.pricing.remove(ticket)
    }

    private func startPriceRequest(_ ticket: PriceTicket) {
        guard entitlementState.grantsPaidAccess, scanProgress.pricing.insert(ticket).inserted else { return }
        scanProgress.priceIssues[ticket] = nil
        let start = ContinuousClock.now
        priceRequests[ticket] = Task { [weak self, scanner, polling] in
            let outcome = await polling.priceResult(ticket, scanner: scanner)
            guard let self, !Task.isCancelled else { return }
            priceRequests[ticket] = nil
            scanProgress.pricing.remove(ticket)
            guard case .answer(let answer) = outcome else {
                if case .issue(let issue) = outcome {
                    scanProgress.priceIssues[ticket] = issue
                    track("watch_price_resolved", properties: ["result": issue.rawValue, "duration_ms": Self.milliseconds(since: start)])
                }
                return
            }
            if let report = answer.report { scanProgress.reports[ticket] = report }
            guard case .ready(let estimate) = answer.price, estimate.valueCents > 0 else {
                track("watch_price_resolved", properties: ["result": "none", "duration_ms": Self.milliseconds(since: start)])
                return
            }
            lastScanTimings.priceMs = Int(Self.milliseconds(since: start))
            track("watch_price_resolved", properties: ["result": "ready", "duration_ms": Self.milliseconds(since: start)])
            scanProgress.prices[ticket] = estimate
            var updatedWatch = false
            for watch in watches where watch.price?.ticket == ticket {
                service.setPrice(estimate, watchID: watch.id)
                updatedWatch = true
            }
            if updatedWatch { refresh() }
        }
    }

    private func cancelScanRequests() {
        pictureRequests.values.forEach { $0.cancel() }
        pictureRequests.removeAll()
        priceRequests.values.forEach { $0.cancel() }
        priceRequests.removeAll()
        scanProgress.clear()
    }

    /// Asks again for recent watches with no value. The server answers from its cache for 30 days, so this stays cheap.
    private func resumeMissingPrices() {
        let recent = Date().addingTimeInterval(-30 * 24 * 60 * 60)
        for watch in watches where watch.createdAt > recent && latestValuation(for: watch.id) == nil {
            if let ticket = watch.price?.ticket { requestPrice(ticket) }
        }
    }

    /// The reader's own watch behind a post.
    func ownWatch(for post: FeedPost) -> Watch? {
        post.watchID.flatMap { id in watches.first { $0.id == id } }
    }

    func savePhoto(_ data: Data, watchID: UUID) throws -> String {
        try service.savePhoto(data, watchID: watchID)
    }

    @discardableResult
    func addWatch(_ draft: WatchDraft) throws -> Watch {
        let watch = try service.addWatch(draft)
        refresh()
        return watch
    }

    /// Best-effort. A failed write must not undo a saved watch.
    func recordScanFeedback(
        scanID: String,
        brand: String,
        model: String,
        reference: String,
        scannedBrand: String,
        scannedModel: String
    ) {
        guard let client = authManager.client else { return }
        let corrected = brand.trimmingCharacters(in: .whitespacesAndNewlines).localizedCaseInsensitiveCompare(scannedBrand) != .orderedSame
            || model.trimmingCharacters(in: .whitespacesAndNewlines).localizedCaseInsensitiveCompare(scannedModel) != .orderedSame
        let feedback = ScanFeedback(
            scanID: scanID,
            confirmedBrand: brand,
            confirmedModel: model,
            confirmedReference: reference.isEmpty ? nil : reference,
            wasCorrected: corrected,
            prepareMs: lastScanTimings.prepareMs,
            uploadMs: lastScanTimings.uploadMs,
            idMs: lastScanTimings.idMs,
            priceMs: lastScanTimings.priceMs
        )
        Task {
            try? await client.recordScanFeedback(feedback)
        }
    }

    func updateWatch(_ watch: Watch) throws {
        try service.updateWatch(watch)
        refresh()
    }

    func deleteWatch(id: UUID) throws {
        try service.deleteWatch(id: id)
        refresh()
    }

    var lastWear: (watch: Watch, wornOn: Date)? {
        guard let entry = wearLogs.max(by: { $0.wornOn < $1.wornOn }),
              let watch = watches.first(where: { $0.id == entry.watchID }) else { return nil }
        return (watch, entry.wornOn)
    }

    func wearToday(for watchID: UUID) -> WearLogEntry? {
        wearLogs(for: watchID).first { Calendar.current.isDateInToday($0.wornOn) }
    }

    var todaysWear: (watch: Watch, entry: WearLogEntry)? {
        guard let entry = wearLogs
            .filter({ Calendar.current.isDateInToday($0.wornOn) })
            .max(by: { $0.createdAt < $1.createdAt }),
              let watch = watches.first(where: { $0.id == entry.watchID }) else { return nil }
        return (watch, entry)
    }

    func isPostedToFeed(_ entry: WearLogEntry?) -> Bool {
        guard let postID = entry?.feedPostID else { return false }
        return feedPosts.contains { $0.id == postID }
    }

    /// Logs the wear first, so a failed Feed post never loses it.
    func logWearToday(watch: Watch, note: String, photoData: Data? = nil, postsToFeed: Bool) throws {
        defer { refresh() }
        let entry = try service.logWear(watchID: watch.id, on: Date(), note: note, photoData: photoData)
        guard postsToFeed else { return }
        _ = try service.postWear(entryID: entry.id)
    }

    @discardableResult
    func addWishlistItem(_ draft: WishlistDraft) throws -> WishlistItem {
        let item = try service.addWishlistItem(draft)
        refresh()
        return item
    }

    func updateWishlistItem(_ item: WishlistItem) throws {
        try service.updateWishlistItem(item)
        refresh()
    }

    func deleteWishlistItem(id: UUID) throws {
        try service.deleteWishlistItem(id: id)
        refresh()
    }

    func reorderWishlist(ids: [UUID]) throws {
        try service.reorderWishlist(ids: ids)
        refresh()
    }

    @discardableResult
    func moveWishlistItemToCollection(id: UUID, confirmation: MoveToCollectionDraft) throws -> Watch {
        let watch = try service.moveWishlistItemToCollection(id: id, confirmation: confirmation)
        refresh()
        return watch
    }

    func completeOnboarding(path: String) {
        onboarding.completed = true
        onboarding.currentStep = .done
        onboarding.tourPending = LaunchConfiguration.showsTour
        saveOnboarding()
        track("onboarding_completed", properties: ["path": path])
    }

    func finishTour(completed: Bool, lastStop: String?) {
        onboarding.tourPending = false
        saveOnboarding()
        track("tour_finished", properties: ["completed": String(completed), "last_stop": lastStop ?? "none"])
    }

    /// First-week steps for Collection. `nil` once finished, dismissed, or never started.
    var setupChecklist: SetupChecklist? {
        let answers = onboarding.answers
        guard onboarding.completed, !onboarding.setupDismissed, !isDemoCollection,
              answers.watchCount != nil else { return nil }
        let checklist = SetupChecklist.make(
            intent: answers.watchIntent,
            goal: answers.goal,
            progress: SetupChecklist.Progress(
                ownedCount: watches.count,
                hasCost: watches.contains { $0.costCents != nil },
                hasBoxOrPapers: watches.contains { $0.hasBox != nil || $0.hasPapers != nil },
                savedCount: wishlist.count,
                hasTargetPrice: wishlist.contains { item in
                    let listed = WatchCatalog.references.first {
                        $0.brand == item.brand && $0.referenceNumber == item.reference
                    }
                    return item.estimatedPriceCents != listed?.estimatedMarketValueCents
                },
                wearCount: wearLogs.count
            )
        )
        return checklist.next == nil ? nil : checklist
    }

    func dismissSetup() {
        track("setup_dismissed", properties: ["done": "\(setupChecklist?.doneCount ?? 0)"])
        onboarding.setupDismissed = true
        saveOnboarding()
    }

    func startTrial(plan: EntitlementState.Plan, offer: EntitlementState.Offer = .listPrice) {
        service.startTrial(plan: plan, offer: offer)
        refresh()
        presentTrialFollowUp()
    }

    /// StoreKit purchase used by the Paywall and Rescue CTAs. UI tests keep a stub that succeeds immediately.
    @discardableResult
    func purchase(plan: EntitlementState.Plan, offer: EntitlementState.Offer = .listPrice) async -> Bool {
        lastPurchaseError = nil
        switch await purchases.purchase(plan: plan, offer: offer) {
        case .entitled:
            refresh()
            if paywallPlacement == .scanPrice { scanPricePaywallUnlocked = true }
            presentTrialFollowUp()
            return true
        case .cancelled:
            return false
        case .pending:
            lastPurchaseError = "This purchase is waiting for approval."
            return false
        case .failed(let message):
            lastPurchaseError = message
            return false
        }
    }

    private func presentTrialFollowUp() {
        if onboarding.notificationPromptShown {
            refreshTrialReminder()
        } else {
            showNotificationPrompt = true
        }
    }

    /// Schedules the reminder when notifications are already allowed. Never asks.
    func refreshTrialReminder() {
        let state = entitlementState
        guard state.status == .trialing else { return }
        Task {
            if await TrialReminder.schedule(for: state) == .scheduled {
                track("trial_reminder_scheduled")
            }
        }
    }

    func continueFree() {
        TrialReminder.cancel()
        service.continueFree()
        refresh()
    }

    func restorePurchases() {
        _ = service.restorePurchases()
        refresh()
    }

    @discardableResult
    func restorePurchasesFromStore() async -> Bool {
        lastPurchaseError = nil
        switch await purchases.restore() {
        case .entitled:
            refresh()
            if paywallPlacement == .scanPrice { scanPricePaywallUnlocked = true }
            return true
        case .cancelled, .pending:
            return false
        case .failed(let message):
            lastPurchaseError = message
            refresh()
            return false
        }
    }

    func refreshEntitlements() async {
        await purchases.entitlements.refresh()
        refresh()
    }

    func dismissNotificationPrompt() {
        showNotificationPrompt = false
        service.markNotificationPromptShown()
        refresh()
    }

    func requestNotifications() {
        showNotificationPrompt = false
        service.markNotificationPromptShown()
        refresh()
        track("notification_prompt", properties: ["action": "enable"])
        refreshTrialReminder()
    }

    func addWishlistSample() {
        let sample = WishlistItem.sampleRecommendation(ownerID: profile.id)
        let draft = WishlistDraft(
            brand: sample.brand ?? "Grand Seiko",
            model: sample.model ?? "Snowflake",
            reference: sample.reference ?? "SBGA211",
            estimatedPriceCents: sample.estimatedPriceCents,
            notes: sample.notes,
            artworkStyle: sample.artworkStyle,
            catalogID: SampleWatchCatalog.grandSeikoSnowflake.id
        )
        _ = try? addWishlistItem(draft)
    }

    /// Free collectors keep market prices after the one-time reveal only while they stay paid.
    var locksMarketPrices: Bool {
        !entitlementState.grantsPaidAccess && preferences.collectionValueRevealedAt != nil
    }

    var canRevealCollectionValue: Bool {
        let owned = SampleWatchCatalog.ownedWatchCount(
            usedDemoCollection: onboarding.usedDemoCollection,
            watches: watches
        )
        return !entitlementState.grantsPaidAccess && preferences.collectionValueRevealedAt == nil && owned > 0 && !valuations.isEmpty
    }

    func revealCollectionValueIfNeeded() {
        guard canRevealCollectionValue else { return }
        // Seeded UI-test collections skip the one-time reveal so existing journeys stay on Collection.
        if LaunchConfiguration.collectionCount != nil { return }
        guard paywallPlacement == nil else { return }
        track("collection_value_revealed")
        presentPaywall(.priceReveal)
    }

    func presentPaywall(_ placement: PaywallPlacement, scanContext: ScanPaywallContext? = nil) {
        scanPricePaywallUnlocked = false
        scanPaywallContext = placement == .scanPrice ? scanContext : nil
        paywallPlacement = placement
        track("paywall_viewed", properties: ["placement": placement.rawValue])
    }

    /// Closing the one-time reveal paywall locks free prices. Buying keeps them visible.
    func finishPaywall() {
        if paywallPlacement == .priceReveal, canRevealCollectionValue {
            var next = preferences
            next.collectionValueRevealedAt = Date()
            updatePreferences(next)
        }
        scanPaywallContext = nil
        paywallPlacement = nil
    }

    func redeemFriendCode(_ code: String) throws {
        _ = try service.redeemFriendCode(code)
        refresh()
    }

    @discardableResult
    func createFeedPost(_ draft: FeedPostDraft) throws -> FeedPost {
        let post = try service.createFeedPost(draft)
        refresh()
        return post
    }

    func updateFeedPost(id: UUID, with draft: FeedPostDraft) throws {
        _ = try service.updateFeedPost(id: id, with: draft)
        refresh()
    }

    func deleteFeedPost(id: UUID) throws {
        try service.deleteFeedPost(id: id)
        refresh()
    }

    func toggleLike(postID: UUID) throws {
        _ = try service.toggleLike(postID: postID)
        refresh()
    }

    func reportContent(_ target: ReportTarget, reason: String, details: String? = nil) throws {
        _ = try service.reportContent(target, reason: reason, details: details)
        refresh()
    }

    func blockUser(_ collector: MessageCollector) throws {
        _ = try service.blockUser(
            blockedID: collector.id,
            displayName: collector.resolvedDisplayName,
            handle: collector.resolvedHandle
        )
        refresh()
    }

    // MARK: - Comments

    func commentThreads(for postID: UUID) -> [CommentThread] {
        CommentThread.threads(from: comments.filter { $0.postID == postID })
    }

    func commentCount(for postID: UUID) -> Int {
        comments.reduce(0) { $0 + ($1.postID == postID ? 1 : 0) }
    }

    func canComment(on post: FeedPost) -> Bool {
        isFeedUnlocked || post.authorID == profile.id
    }

    @discardableResult
    func addComment(postID: UUID, replyingTo replyID: UUID?, body: String) throws -> FeedComment {
        let comment = try service.addComment(postID: postID, replyingTo: replyID, body: body)
        refresh()
        return comment
    }

    func toggleCommentLike(commentID: UUID) throws {
        _ = try service.toggleCommentLike(commentID: commentID)
        refresh()
    }

    func deleteComment(commentID: UUID) throws {
        try service.deleteComment(commentID: commentID)
        refresh()
    }

    // MARK: - Collectors

    var currentCollector: MessageCollector {
        MessageCollector(
            id: profile.id,
            displayName: profile.resolvedDisplayName,
            handle: profile.resolvedHandle
        )
    }

    /// Everyone but you and collectors you blocked.
    var otherCollectors: [MessageCollector] {
        let blocked = Set(blockedUsers.map(\.blockedID))
        return FeedSeed.profiles.map(\.collector).filter { !blocked.contains($0.id) }
    }

    func collector(handle: String) -> MessageCollector? {
        let normalized = Profile.normalizedHandle(handle)
        return ([currentCollector] + otherCollectors).first { $0.resolvedHandle == normalized }
    }

    func collectorProfile(id: UUID) -> CollectorProfile? {
        if id == profile.id {
            return CollectorProfile(
                collector: currentCollector,
                bio: profile.bio,
                watches: watches.map(CollectorWatch.init(watch:)),
                wishlist: wishlist.map(CollectorWatch.init(item:)),
                collectionValueCents: profile.showCollectionValue && !watches.isEmpty && !lacksAnyValue ? collectionValueCents : nil,
                wearingToday: todaysWear.map { CollectorWatch(watch: $0.watch) },
                isPaid: entitlementState.grantsPaidAccess
            )
        }
        guard otherCollectors.contains(where: { $0.id == id }) else { return nil }
        return FeedSeed.profiles.first { $0.id == id }
    }

    /// Collectors who show their collection total, highest first.
    func leaderboard() -> [LeaderboardEntry] {
        ([profile.id] + otherCollectors.map(\.id))
            .compactMap { collectorProfile(id: $0) }
            .compactMap { profile in profile.collectionValueCents.map { (profile, $0) } }
            .sorted { lhs, rhs in
                if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
                return lhs.0.collector.resolvedDisplayName < rhs.0.collector.resolvedDisplayName
            }
            .enumerated()
            .map { index, ranked in
                LeaderboardEntry(
                    collector: ranked.0.collector,
                    rank: index + 1,
                    collectionValueCents: ranked.1,
                    watchCount: ranked.0.watches.count
                )
            }
    }

    // MARK: - Follows

    /// Newest first.
    func followList(_ kind: FollowListKind, of collectorID: UUID) -> [MessageCollector] {
        let edges = follows.sorted { $0.createdAt > $1.createdAt }
        let ids = switch kind {
        case .followers: edges.filter { $0.followeeID == collectorID }.map(\.followerID)
        case .following: edges.filter { $0.followerID == collectorID }.map(\.followeeID)
        }
        let known = Dictionary(
            ([currentCollector] + otherCollectors).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return ids.compactMap { known[$0] }
    }

    func isFollowing(_ collectorID: UUID) -> Bool {
        follows.contains { $0.followerID == profile.id && $0.followeeID == collectorID }
    }

    func setFollowing(_ collectorID: UUID, _ isFollowing: Bool) throws {
        try service.setFollowing(collectorID, isFollowing)
        refresh()
    }

    @discardableResult
    func simulateNewFollower() -> MessageCollector? {
        let actor = service.simulateNewFollower()
        refresh()
        return actor
    }

    /// Mentions resolve by handle, so two collectors cannot share one.
    func isHandleAvailable(_ handle: String) -> Bool {
        let normalized = Profile.normalizedHandle(handle)
        return !FeedSeed.profiles.contains { $0.collector.resolvedHandle == normalized }
    }

    var openablePosts: [FeedPost] {
        FeedPreviewGate.openablePosts(feedPosts, unlocked: isFeedUnlocked, viewerID: profile.id)
    }

    // MARK: - Notifications

    var unreadNotificationCount: Int {
        notifications.reduce(0) { $0 + ($1.isRead ? 0 : 1) }
    }

    func markNotificationsRead() {
        service.markNotificationsRead()
        refresh()
    }

    @discardableResult
    func simulateFeedActivity() -> Int {
        let created = service.simulateFeedActivity()
        refresh()
        return created.count
    }

    /// Tester control: fills the next invite slot the way a real friend would.
    func simulateFriendJoined() {
        guard let next = LocalStoreMutations.testerInviteeIDs.first(where: {
            !inviteGate.acceptedInviteeIDs.contains($0)
        }) else { return }
        _ = service.redeemInvite(inviteeID: next)
        refresh()
    }

    func unblockUser(blockedID: UUID) throws {
        try service.unblockUser(blockedID: blockedID)
        refresh()
    }

    func setAvatar(_ jpeg: Data?) throws {
        try service.setAvatar(jpeg)
        refresh()
    }

    /// Only your own photo exists on this device. Every save gets a new file name, so the path is the cache key.
    func avatarImage(for collectorID: UUID?) -> UIImage? {
        guard collectorID == profile.id, let path = profile.avatarURL else { return nil }
        if let cachedAvatar, cachedAvatar.path == path { return cachedAvatar.image }
        guard let data = photoData(for: path), let image = UIImage(data: data) else { return nil }
        cachedAvatar = (path, image)
        return image
    }

    func updateProfile(displayName: String, handle: String, bio: String?) {
        service.updateProfile(displayName: displayName, handle: handle, bio: bio)
        refresh()
    }

    func setDisplayName(_ name: String) {
        updateProfile(displayName: name, handle: profile.handle, bio: profile.bio)
    }

    func signInWithApple(name: String?) {
        signInWithApple(payload: AppleSignInPayload(fullName: name))
    }

    func signInWithApple(payload: AppleSignInPayload) {
        if let name = payload.fullName { setDisplayName(name) }
        var next = preferences
        next.signedInWithApple = true
        updatePreferences(next)
        track("account_sign_in", properties: ["provider": "apple", "signed_in": "true"])
        Task { [authManager, cloudSync, feedSync] in
            _ = await authManager.signInWithApple(payload: payload)
            await cloudSync?.sync()
            await feedSync?.sync()
        }
    }

    func setShowsCollectionValue(_ isShown: Bool) {
        service.setShowsCollectionValue(isShown)
        refresh()
    }

    func setDailyWearReminder(_ enabled: Bool) {
        service.setDailyWearReminder(enabled)
        refresh()
    }

    func updatePreferences(_ next: CollectorPreferences) {
        service.updatePreferences(next)
        refresh()
    }

    func setHapticsEnabled(_ enabled: Bool) {
        var next = preferences
        next.hapticsEnabled = enabled
        updatePreferences(next)
    }

    func setAppearance(_ appearance: AppearancePreference) {
        var next = preferences
        next.appearance = appearance
        updatePreferences(next)
    }

    func addNoteTag(_ tag: String) {
        var next = preferences
        next.customNoteTags.append(tag)
        updatePreferences(next)
        track("note_tag_added", properties: ["count": "\(next.customNoteTags.count)"])
    }

    func deleteNoteTag(_ tag: String) {
        var next = preferences
        next.customNoteTags.removeAll { $0 == tag }
        updatePreferences(next)
        track("note_tag_deleted", properties: ["count": "\(next.customNoteTags.count)"])
    }

    func toggleAppleSignIn() {
        var next = preferences
        next.signedInWithApple.toggle()
        updatePreferences(next)
        track("account_sign_in", properties: ["provider": "apple", "signed_in": next.signedInWithApple ? "true" : "false"])
        if next.signedInWithApple {
            Task { [authManager, cloudSync, feedSync] in
                _ = await authManager.signInWithApple(payload: AppleSignInPayload())
                await cloudSync?.sync()
                await feedSync?.sync()
            }
        } else {
            Task { [authManager = self.authManager] in
                await authManager.signOut()
            }
        }
    }

    func toggleGoogleSignIn() {
        var next = preferences
        next.signedInWithGoogle.toggle()
        updatePreferences(next)
        track("account_sign_in", properties: ["provider": "google", "signed_in": next.signedInWithGoogle ? "true" : "false"])
    }

    func setTesterFeedProgress(_ count: Int) {
        service.setTesterFeedProgress(count)
        refresh()
    }

    func setTesterPlan(_ plan: EntitlementState.Plan, offer: EntitlementState.Offer = .listPrice) {
        TrialReminder.cancel()
        service.setTesterPlan(plan, offer: offer)
        refresh()
    }

    func resetToOnboarding() {
        TrialReminder.cancel()
        cancelScanRequests()
        service.resetForTesting()
        scanPaywallContext = nil
        paywallPlacement = nil
        showNotificationPrompt = false
        refresh()
        resetMessaging()
        track("tester_reset_onboarding")
    }

    func loadDemoCollectionFromProfile() {
        service.seedDemoCollection()
        refresh()
    }

    func deleteAccount() {
        TrialReminder.cancel()
        cancelScanRequests()
        service.deleteAccount()
        WatchPictureStore.shared.removeAll()
        scanPaywallContext = nil
        paywallPlacement = nil
        showNotificationPrompt = false
        messaging.stop()
        refresh()
        resetMessaging()
        Task { [authManager, cloudSync, feedSync] in
            await cloudSync?.stop()
            await feedSync?.stop()
            await authManager.deleteAccountAndClearSession()
            cloudSync?.resume()
            feedSync?.resume()
        }
    }

    func trackShareInvite() {
        track("share_tapped", properties: ["surface": "feed_invite"])
        track("referral_sent", properties: ["accepted_count": "\(acceptedInviteCount)", "source": "share"])
    }
}

enum PaywallPlacement: String, Identifiable {
    case onboardingEnd = "onboarding_end"
    case featureGate = "feature_gate"
    case settingsUpgrade = "settings_upgrade"
    case priceReveal = "price_reveal"
    case priceLock = "price_lock"
    case scanPrice = "scan_price"

    var id: String { rawValue }
}
