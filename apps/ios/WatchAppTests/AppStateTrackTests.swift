import Combine
import XCTest
@testable import WatchApp

/// `track` never publishes, so every action has to publish its own changes.
@MainActor
final class AppStateTrackTests: XCTestCase {
    private var directory: URL!
    private var state: AppState!
    private var publishes = 0
    private var subscription: AnyCancellable?

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("watchapp-track-\(UUID().uuidString)", isDirectory: true)
        state = AppState(service: LocalWatchAppService(directory: directory))
        subscription = state.objectWillChange.sink { [weak self] in self?.publishes += 1 }
    }

    override func tearDown() async throws {
        subscription = nil
        state = nil
        Haptics.userEnabled = true
        try? FileManager.default.removeItem(at: directory)
    }

    func testTrackRecordsInOrderWithoutPublishing() {
        let names = ["collection_chart_range", "collection_sorted", "post_opened"]
        names.forEach { state.track($0, properties: ["n": $0]) }
        XCTAssertEqual(publishes, 0)

        let events = state.service.loadSnapshot().events
        XCTAssertEqual(events.map(\.name), ["app_opened"] + names)
        XCTAssertEqual(events.last?.properties, ["n": "post_opened"])
        XCTAssertEqual(events.last?.userID, state.profile.id)

        // Any later save carries the events with it.
        state.setDailyWearReminder(true)
        let reloaded = LocalWatchAppService(directory: directory).loadSnapshot().events
        XCTAssertEqual(Array(reloaded.map(\.name).prefix(4)), ["app_opened"] + names)
    }

    func testShareInviteRecordsBothEventsWithoutPublishing() {
        state.trackShareInvite()
        XCTAssertEqual(publishes, 0)
        XCTAssertEqual(eventNames.suffix(2), ["share_tapped", "referral_sent"])
    }

    func testOnboardingActionsPublishTheirChanges() {
        assertPublishes("record step", event: "onboarding_step") { state.recordOnboardingStep(.reveal) }
        XCTAssertEqual(state.onboarding.currentStep, .reveal)

        var answers = OnboardingAnswers.empty
        answers.favoriteMakers = ["Omega"]
        assertPublishes("answers") { state.applyAnswers(answers) }
        XCTAssertEqual(state.profile.favoriteMakers, ["Omega"])

        assertPublishes("complete", event: "onboarding_completed") { state.completeOnboarding(path: "first_watch") }
        XCTAssertFalse(state.shouldShowOnboarding)
    }

    func testDemoAndResetPublishTheirChanges() {
        assertPublishes("reset", event: "tester_reset_onboarding") { state.resetToOnboarding() }
        XCTAssertTrue(state.shouldShowOnboarding)
        XCTAssertTrue(state.watches.isEmpty)

        assertPublishes("demo from Profile") { state.loadDemoCollectionFromProfile() }
        XCTAssertTrue(state.isDemoCollection)
    }

    func testNotificationPromptPublishesItsChanges() throws {
        state.completeOnboarding(path: "first_watch")
        XCTAssertFalse(state.showNotificationPrompt, "Free collectors have nothing to be reminded about")
        state.startTrial(plan: .standardAnnual)
        XCTAssertTrue(state.showNotificationPrompt)
        assertPublishes("enable", event: "notification_prompt") { state.requestNotifications() }
        XCTAssertFalse(state.showNotificationPrompt)
        XCTAssertTrue(state.onboarding.notificationPromptShown)

        state.showNotificationPrompt = true
        assertPublishes("dismiss") { state.dismissNotificationPrompt() }
        XCTAssertFalse(state.showNotificationPrompt)
    }

    func testChecklistWaitsForOnboardingAndOpensOnTheFirstWatch() {
        XCTAssertNil(state.setupChecklist, "Skipped onboarding has no checklist")
        var answers = OnboardingAnswers.empty
        answers.watchCount = CollectionSize.answer(3)
        state.applyAnswers(answers)
        XCTAssertNil(state.setupChecklist, "The checklist waits for onboarding to end")
        state.completeOnboarding(path: "owner")
        XCTAssertEqual(state.setupChecklist?.next?.step, .addOwnedWatch)
        state.dismissSetup()
        XCTAssertNil(state.setupChecklist)
    }

    func testTourWaitsUntilItIsFinishedAndSurvivesARelaunch() throws {
        XCTAssertFalse(state.onboarding.tourPending)
        state.onboarding.tourPending = true
        let decoded = try JSONDecoder().decode(OnboardingState.self, from: JSONEncoder().encode(state.onboarding))
        XCTAssertTrue(decoded.tourPending)
        assertPublishes("tour", event: "tour_finished") { state.finishTour(completed: true, lastStop: "profile") }
        XCTAssertFalse(state.onboarding.tourPending)
    }

    func testAppleSignInKeepsTheNameWhenAppleSharesNone() {
        state.signInWithApple(name: "Sam Lee")
        state.signInWithApple(name: nil)
        XCTAssertTrue(state.preferences.signedInWithApple)
        XCTAssertEqual(state.profile.displayName, "Sam Lee")
    }

    func testScanPaywallContextCannotLeakIntoAnotherPaywall() {
        let context = ScanPaywallContext(identification: .manual, photoData: Data([1, 2, 3]))
        state.presentPaywall(.scanPrice, scanContext: context)
        XCTAssertEqual(state.scanPaywallContext?.photoData, context.photoData)
        state.finishPaywall()
        XCTAssertNil(state.scanPaywallContext)
        XCTAssertNil(state.paywallPlacement)

        state.presentPaywall(.scanPrice, scanContext: context)
        state.presentPaywall(.settingsUpgrade)
        XCTAssertNil(state.scanPaywallContext)
        XCTAssertEqual(state.paywallPlacement, .settingsUpgrade)
    }

    func testPaywallActionsPublishTheirChanges() {
        assertPublishes("present", event: "paywall_viewed") { state.presentPaywall(.settingsUpgrade) }
        XCTAssertEqual(state.paywallPlacement, .settingsUpgrade)
        assertPublishes("trial") { state.startTrial(plan: .standardAnnual, offer: .rescue) }
        XCTAssertEqual(state.entitlementState.plan, .standardAnnual)
        assertPublishes("continue free") { state.continueFree() }
        assertPublishes("restore") { state.restorePurchases() }
        assertPublishes("dismiss") { state.paywallPlacement = nil }
    }

    func testScanPaywallDismissalDoesNotTreatCachedPaidAccessAsAPurchase() {
        state.setTesterPlan(.standardAnnual)
        state.presentPaywall(.scanPrice)
        state.finishPaywall()
        XCTAssertTrue(state.entitlementState.grantsPaidAccess)
        XCTAssertFalse(state.scanPricePaywallUnlocked)
    }

    func testScanPaywallResumesOnlyAfterPurchaseOrRestoreInThatPresentation() async {
        state.presentPaywall(.scanPrice)
        let purchased = await state.purchase(plan: .standardAnnual)
        XCTAssertTrue(purchased)
        state.finishPaywall()
        XCTAssertTrue(state.scanPricePaywallUnlocked)

        state.presentPaywall(.scanPrice)
        XCTAssertFalse(state.scanPricePaywallUnlocked)
        let restored = await state.restorePurchasesFromStore()
        XCTAssertTrue(restored)
        state.finishPaywall()
        XCTAssertTrue(state.scanPricePaywallUnlocked)

        state.presentPaywall(.settingsUpgrade)
        XCTAssertFalse(state.scanPricePaywallUnlocked)
    }

    func testMessagingPublishesItsChanges() throws {
        let threadID = MessageSeed.mayaThreadID
        assertPublishes("read") { state.markThreadRead(threadID) }
        try assertPublishes("send", event: "message_sent") {
            try state.sendMessage(threadID: threadID, body: "On the wrist")
        }
        let message = try XCTUnwrap(state.messages(in: threadID).last)
        XCTAssertEqual(message.body, "On the wrist")
        XCTAssertEqual(state.messageThreads.first?.id, threadID)

        try assertPublishes("react", event: "message_reacted") {
            try state.toggleReaction(threadID: threadID, messageID: message.id, emoji: "🔥")
        }
        XCTAssertEqual(state.messages(in: threadID).last?.reactions.values.first, "🔥")
    }

    func testProfileAndTesterControlsPublishTheirChanges() {
        assertPublishes("apple", event: "account_sign_in") { state.toggleAppleSignIn() }
        XCTAssertTrue(state.preferences.signedInWithApple)
        assertPublishes("google", event: "account_sign_in") { state.toggleGoogleSignIn() }
        XCTAssertTrue(state.preferences.signedInWithGoogle)
        assertPublishes("haptics") { state.setHapticsEnabled(false) }
        XCTAssertFalse(Haptics.userEnabled)
        assertPublishes("appearance") { state.setAppearance(.dark) }
        assertPublishes("reminder") { state.setDailyWearReminder(true) }
        assertPublishes("profile") { state.updateProfile(displayName: "Sam", handle: "sam.wrist", bio: "Divers") }
        assertPublishes("tester plan") { state.setTesterPlan(.standardMonthly) }
        assertPublishes("friend joined") { state.simulateFriendJoined() }
        assertPublishes("feed progress") { state.setTesterFeedProgress(3) }
        XCTAssertTrue(state.isFeedUnlocked)
        assertPublishes("feed activity") { state.simulateFeedActivity() }
        assertPublishes("notifications read") { state.markNotificationsRead() }
        XCTAssertEqual(state.unreadNotificationCount, 0)
        assertPublishes("delete account") { state.deleteAccount() }
        XCTAssertTrue(state.shouldShowOnboarding)
    }

    func testCollectionWishlistAndFeedPublishTheirChanges() throws {
        try assertPublishes("add watch") { try addWatch() }
        let watch = try XCTUnwrap(state.watches.first)
        try assertPublishes("update watch") { try state.updateWatch(watch) }
        try assertPublishes("log wear") {
            try state.logWearToday(watch: watch, note: "Desk day", postsToFeed: true)
        }
        assertPublishes("add wishlist") { state.addWishlistSample() }
        let item = try XCTUnwrap(state.wishlist.first)
        try assertPublishes("update wishlist") { try state.updateWishlistItem(item) }
        try assertPublishes("reorder wishlist") { try state.reorderWishlist(ids: [item.id]) }
        try assertPublishes("delete wishlist") { try state.deleteWishlistItem(id: item.id) }

        state.setTesterFeedProgress(3)
        let post = try XCTUnwrap(state.feedPosts.first { $0.authorID == FeedSeed.mayaID })
        try assertPublishes("like") { try state.toggleLike(postID: post.id) }
        try assertPublishes("comment") { try state.addComment(postID: post.id, replyingTo: nil, body: "Great dial") }
        let comment = try XCTUnwrap(state.comments.first { $0.body == "Great dial" })
        try assertPublishes("comment like") { try state.toggleCommentLike(commentID: comment.id) }
        try assertPublishes("delete comment") { try state.deleteComment(commentID: comment.id) }
        let maya = try XCTUnwrap(state.collectorProfile(id: FeedSeed.mayaID)).collector
        try assertPublishes("block") { try state.blockUser(maya) }
        XCTAssertFalse(state.feedPosts.contains { $0.authorID == FeedSeed.mayaID })
        try assertPublishes("unblock") { try state.unblockUser(blockedID: maya.id) }
        try assertPublishes("delete watch") { try state.deleteWatch(id: watch.id) }
        XCTAssertTrue(state.watches.isEmpty)
    }

    // MARK: - Helpers

    private var eventNames: [String] { state.service.loadSnapshot().events.map(\.name) }

    /// The action publishes, ends with the views' copy equal to the services, and records its event last.
    private func assertPublishes(
        _ label: String,
        event: String? = nil,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ action: () throws -> Void
    ) rethrows {
        publishes = 0
        try action()
        XCTAssertGreaterThan(publishes, 0, "\(label) did not publish", file: file, line: line)
        if let event {
            XCTAssertEqual(eventNames.last, event, label, file: file, line: line)
        }

        let saved = state.service.loadSnapshot()
        func check<Value: Equatable>(_ name: String, _ shown: Value, _ stored: Value) {
            XCTAssertEqual(shown, stored, "\(label) left \(name) stale", file: file, line: line)
        }
        check("profile", state.profile, saved.profile)
        check("watches", state.watches, saved.watches)
        check("valuations", state.valuations, saved.valuations)
        check("wishlist", state.wishlist, saved.wishlist)
        check("wearLogs", state.wearLogs, saved.wearLogs)
        check("feedPosts", state.feedPosts, saved.feedPosts)
        check("entitlement", state.entitlement, saved.entitlement)
        check("entitlementState", state.entitlementState, saved.entitlementState)
        check("inviteGate", state.inviteGate, saved.inviteGate)
        check("onboarding", state.onboarding, saved.onboarding)
        check("acceptedInviteCount", state.acceptedInviteCount, saved.acceptedInviteCount)
        check("referrals", state.referrals, saved.referrals)
        check("reports", state.reports, saved.reports)
        check("blockedUsers", state.blockedUsers, saved.blockedUsers)
        check("dailyWearReminderEnabled", state.dailyWearReminderEnabled, saved.dailyWearReminderEnabled)
        check("preferences", state.preferences, saved.preferences)
        check("comments", state.comments, saved.comments)
        check("notifications", state.notifications, saved.notifications)
        check("messageThreads", state.messageThreads, state.messaging.threads())
        for thread in state.messaging.threads() {
            check("messages", state.messagesByThread[thread.id], state.messaging.messages(in: thread.id))
        }
    }

    private func addWatch() throws {
        let sample = SampleWatchCatalog.omegaSpeedmaster
        let result = sample.identification(confidence: sample.sampleConfidence)
        try state.addWatch(
            WatchDraft(
                brand: result.brand,
                model: result.model,
                reference: result.referenceNumber,
                costCents: 100_000,
                identificationStatus: .identified,
                identificationConfidence: result.confidence,
                artworkStyle: result.artworkStyle,
                photoPath: nil,
                estimatedMarketValueCents: result.estimatedMarketValueCents,
                historicalSeries: result.historicalSeries
            )
        )
    }
}
