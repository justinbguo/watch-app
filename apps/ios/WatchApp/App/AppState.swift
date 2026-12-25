import Foundation
import Combine

@MainActor
final class AppState: ObservableObject {
    @Published var profile: Profile
    @Published var watches: [Watch]
    @Published var valuations: [WatchValuation]
    @Published var wishlist: [WishlistItem]
    @Published var wearLogs: [WearLogEntry]
    @Published var feedPosts: [FeedPost]
    @Published var entitlement: Entitlement
    @Published var entitlementState: EntitlementState
    @Published var inviteGate: InviteGateState
    @Published var onboarding: OnboardingState
    @Published var acceptedInviteCount: Int
    @Published var events: [AnalyticsEvent]
    @Published var referrals: [Referral]
    @Published var reports: [ContentReport]
    @Published var blockedUsers: [BlockedUser]
    @Published var dailyWearReminderEnabled: Bool
    @Published var preferences: CollectorPreferences
    @Published var comments: [FeedComment]
    @Published var notifications: [FeedNotification]
    @Published var paywallPlacement: PaywallPlacement?
    @Published var showNotificationPrompt = false
    @Published var messageThreads: [MessageThread]
    @Published var messagesByThread: [UUID: [DirectMessage]]

    let service: SupabaseService
    let messaging: MessagingServing

    init(service: SupabaseService, messaging: MessagingServing? = nil) {
        self.service = service
        let snapshot = service.loadSnapshot()
        let store = messaging ?? MockMessagingStore(currentUserID: snapshot.profile.id)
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
        self.events = snapshot.events
        self.referrals = snapshot.referrals
        self.reports = snapshot.reports
        self.blockedUsers = snapshot.blockedUsers
        self.dailyWearReminderEnabled = snapshot.dailyWearReminderEnabled
        self.preferences = snapshot.preferences
        self.comments = snapshot.comments
        self.notifications = snapshot.notifications
        Haptics.userEnabled = snapshot.preferences.hapticsEnabled
        service.track(AnalyticsEvent(name: "app_opened"))
        refresh()
    }

    var isFeedUnlocked: Bool {
        profile.feedUnlockedAt != nil || inviteGate.isUnlocked
    }

    var unreadMessageCount: Int {
        messageThreads.reduce(0) { $0 + max(0, $1.unreadCount) }
    }

    var messagingUserID: UUID {
        messaging.currentUserID
    }

    func messages(in threadID: UUID) -> [DirectMessage] {
        messagesByThread[threadID] ?? messaging.messages(in: threadID)
    }

    func thread(id: UUID) -> MessageThread? {
        messageThreads.first { $0.id == id } ?? messaging.thread(id: id)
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
        PortfolioAggregator.totals(watches: watches, valuations: valuations)
    }

    var collectionValueCents: Int {
        portfolioTotals.valueCents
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
        PortfolioAggregator.latestValuation(for: watchID, in: valuations)
    }

    func series(for watchID: UUID) -> [WatchValuation] {
        PortfolioAggregator.series(for: watchID, in: valuations)
    }

    func portfolioSeries(range: PortfolioRange, now: Date = Date()) -> [PortfolioPoint] {
        PortfolioAggregator.portfolioSeries(
            watches: watches,
            valuations: valuations,
            range: range,
            now: now
        )
    }

    func wearLogs(for watchID: UUID) -> [WearLogEntry] {
        wearLogs
            .filter { $0.watchID == watchID }
            .sorted { $0.wornOn > $1.wornOn }
    }

    func photoData(for path: String) -> Data? {
        service.photoData(path: path)
    }

    func refresh() {
        let snapshot = service.loadSnapshot()
        profile = snapshot.profile
        watches = snapshot.watches
        valuations = snapshot.valuations
        wishlist = snapshot.wishlist
        wearLogs = snapshot.wearLogs
        feedPosts = snapshot.feedPosts
        entitlement = snapshot.entitlement
        entitlementState = snapshot.entitlementState
        inviteGate = snapshot.inviteGate
        onboarding = snapshot.onboarding
        acceptedInviteCount = snapshot.acceptedInviteCount
        events = snapshot.events
        referrals = snapshot.referrals
        reports = snapshot.reports
        blockedUsers = snapshot.blockedUsers
        dailyWearReminderEnabled = snapshot.dailyWearReminderEnabled
        preferences = snapshot.preferences
        comments = snapshot.comments
        notifications = snapshot.notifications
        Haptics.userEnabled = snapshot.preferences.hapticsEnabled
        refreshMessaging()
    }

    func refreshMessaging() {
        messageThreads = messaging.threads()
        messagesByThread = Dictionary(
            uniqueKeysWithValues: messageThreads.map { ($0.id, messaging.messages(in: $0.id)) }
        )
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

    func track(_ name: String, properties: [String: String] = [:]) {
        service.track(AnalyticsEvent(name: name, properties: properties))
        refresh()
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

    func identify(sampleID: String?, photoData: Data?) async -> WatchIdentificationResult {
        await service.identifyWatch(sampleID: sampleID, photoData: photoData)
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
        saveOnboarding()
        track("onboarding_completed", properties: ["path": path])
        if watches.count >= 1 && !onboarding.notificationPromptShown {
            showNotificationPrompt = true
        }
    }

    func exploreDemoCollection() {
        service.seedDemoCollection()
        refresh()
        track("onboarding_completed", properties: ["path": "demo"])
    }

    func startTrial(plan: EntitlementState.Plan, offer: EntitlementState.Offer = .listPrice) {
        service.startTrial(plan: plan, offer: offer)
        refresh()
    }

    func continueFree() {
        service.continueFree()
        refresh()
    }

    func restorePurchases() {
        _ = service.restorePurchases()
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

    func presentPaywall(_ placement: PaywallPlacement) {
        paywallPlacement = placement
        track("paywall_viewed", properties: ["placement": placement.rawValue])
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
                watches: watches.map(CollectorWatch.init(watch:))
            )
        }
        guard otherCollectors.contains(where: { $0.id == id }) else { return nil }
        return FeedSeed.profiles.first { $0.id == id }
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

    func updateProfile(displayName: String, handle: String, bio: String?) {
        service.updateProfile(displayName: displayName, handle: handle, bio: bio)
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

    func toggleAppleSignIn() {
        var next = preferences
        next.signedInWithApple.toggle()
        updatePreferences(next)
        track("account_sign_in", properties: ["provider": "apple", "signed_in": next.signedInWithApple ? "true" : "false"])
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
        service.setTesterPlan(plan, offer: offer)
        refresh()
    }

    func resetToOnboarding() {
        service.resetForTesting()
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
        service.deleteAccount()
        paywallPlacement = nil
        showNotificationPrompt = false
        refresh()
        resetMessaging()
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

    var id: String { rawValue }
}
