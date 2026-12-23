import XCTest
@testable import WatchApp

final class FeedProfileServiceTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WatchAppPhase3-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testFreshStorePersistsUniqueInviteCode() {
        let first = LocalWatchAppService(directory: directory)
        let code = first.loadSnapshot().profile.inviteCode
        XCTAssertEqual(code.count, 8)
        XCTAssertEqual(first.loadSnapshot().inviteGate.inviteCode, code)

        let second = LocalWatchAppService(directory: directory)
        XCTAssertEqual(second.loadSnapshot().profile.inviteCode, code)
    }

    func testRedeemFriendCodeUnlocksAtThreeAndRejectsOwnOrDuplicate() throws {
        let service = LocalWatchAppService(directory: directory)
        let own = service.loadSnapshot().profile.inviteCode
        XCTAssertThrowsError(try service.redeemFriendCode(own)) { error in
            XCTAssertEqual(error as? InviteRedeemError, .ownCode)
        }
        XCTAssertThrowsError(try service.redeemFriendCode("   ")) { error in
            XCTAssertEqual(error as? InviteRedeemError, .emptyCode)
        }

        _ = try service.redeemFriendCode("friend-a")
        XCTAssertEqual(service.loadSnapshot().acceptedInviteCount, 1)
        XCTAssertFalse(service.loadSnapshot().inviteGate.isUnlocked)
        XCTAssertThrowsError(try service.redeemFriendCode("FRIEND-A")) { error in
            XCTAssertEqual(error as? InviteRedeemError, .alreadyRedeemed)
        }

        _ = try service.redeemFriendCode("friend-b")
        _ = try service.redeemFriendCode("friend-c")
        let snapshot = service.loadSnapshot()
        XCTAssertEqual(snapshot.acceptedInviteCount, 3)
        XCTAssertTrue(snapshot.inviteGate.isUnlocked)
        XCTAssertNotNil(snapshot.profile.feedUnlockedAt)
        XCTAssertEqual(snapshot.referrals.count, 3)
        XCTAssertFalse(snapshot.feedPosts.isEmpty)
        XCTAssertTrue(snapshot.events.contains(where: { $0.name == "feed_unlocked" }))
    }

    func testCreatePostHonorsRatingBoundsAndPersists() throws {
        let service = LocalWatchAppService(directory: directory)
        service.setTesterFeedProgress(3)
        XCTAssertThrowsError(
            try service.createFeedPost(
                FeedPostDraft(
                    watchID: nil,
                    watchName: nil,
                    artworkStyle: .generic,
                    photoData: nil,
                    caption: "   ",
                    ratingTenths: 80
                )
            )
        )
        XCTAssertThrowsError(
            try service.createFeedPost(
                FeedPostDraft(
                    watchID: nil,
                    watchName: nil,
                    artworkStyle: .generic,
                    photoData: nil,
                    caption: "Too high",
                    ratingTenths: 140
                )
            )
        ) { error in
            XCTAssertEqual(error as? LocalStoreError, .invalidRating)
        }

        let post = try service.createFeedPost(
            FeedPostDraft(
                watchID: nil,
                watchName: "Rolex Submariner",
                artworkStyle: .submariner,
                photoData: nil,
                caption: "Evening wrist shot",
                ratingTenths: 84
            )
        )
        XCTAssertEqual(post.ratingTenths, 84)
        XCTAssertEqual(post.rating, 8)
        XCTAssertEqual(post.ratingLabel, "8.4")
        XCTAssertEqual(FeedRating.schemaRating(fromTenths: 0), nil)
        XCTAssertEqual(FeedRating.clampedTenths(-4), 0)
        XCTAssertEqual(FeedRating.clampedTenths(140), 100)

        let reloaded = LocalWatchAppService(directory: directory)
        XCTAssertTrue(reloaded.loadSnapshot().feedPosts.contains(where: { $0.id == post.id }))
        XCTAssertTrue(service.loadSnapshot().events.contains(where: { $0.name == "take_posted" }))
    }

    func testLikeReportBlockAndUnblockFilterTheFeed() throws {
        let service = LocalWatchAppService(directory: directory)
        service.setTesterFeedProgress(3)
        let seeded = service.loadSnapshot().feedPosts
        XCTAssertGreaterThanOrEqual(seeded.count, 2)
        let target = try XCTUnwrap(seeded.first)

        let liked = try service.toggleLike(postID: target.id)
        XCTAssertTrue(liked.likedByMe)
        XCTAssertEqual(liked.likeCount, target.likeCount + 1)
        let unliked = try service.toggleLike(postID: target.id)
        XCTAssertFalse(unliked.likedByMe)

        let report = try service.reportPost(postID: target.id, reason: "Spam or scam", details: nil)
        XCTAssertEqual(report.targetType, .post)
        XCTAssertEqual(service.loadSnapshot().reports.count, 1)

        _ = try service.blockUser(
            blockedID: target.authorID,
            displayName: target.resolvedAuthorName,
            handle: target.resolvedHandle
        )
        XCTAssertFalse(service.loadSnapshot().feedPosts.contains(where: { $0.authorID == target.authorID }))
        XCTAssertEqual(service.loadSnapshot().blockedUsers.count, 1)

        try service.unblockUser(blockedID: target.authorID)
        XCTAssertTrue(service.loadSnapshot().feedPosts.contains(where: { $0.authorID == target.authorID }))
        XCTAssertTrue(service.loadSnapshot().blockedUsers.isEmpty)
    }

    func testBlockingEveryAuthorHidesTheEntireFeed() throws {
        let service = LocalWatchAppService(directory: directory)
        service.setTesterFeedProgress(3)
        let authors = Dictionary(
            grouping: service.loadSnapshot().feedPosts,
            by: \.authorID
        )
        XCTAssertGreaterThanOrEqual(authors.count, 2)

        for (authorID, posts) in authors {
            let sample = try XCTUnwrap(posts.first)
            _ = try service.blockUser(
                blockedID: authorID,
                displayName: sample.resolvedAuthorName,
                handle: sample.resolvedHandle
            )
        }

        let snapshot = service.loadSnapshot()
        XCTAssertTrue(snapshot.feedPosts.isEmpty)
        XCTAssertEqual(snapshot.blockedUsers.count, authors.count)
        XCTAssertTrue(snapshot.inviteGate.isUnlocked)
    }

    func testProfileUpdateTesterControlsAndAccountDeletion() throws {
        let service = LocalWatchAppService(directory: directory)
        service.updateProfile(displayName: "Justin Guo", handle: "Justin.G", bio: "Daily wearer")
        var snapshot = service.loadSnapshot()
        XCTAssertEqual(snapshot.profile.displayName, "Justin Guo")
        XCTAssertEqual(snapshot.profile.handle, "@justin.g")
        XCTAssertEqual(snapshot.profile.bio, "Daily wearer")

        service.setDailyWearReminder(true)
        XCTAssertTrue(service.loadSnapshot().dailyWearReminderEnabled)

        service.setTesterFeedProgress(2)
        XCTAssertEqual(service.loadSnapshot().acceptedInviteCount, 2)
        XCTAssertFalse(service.loadSnapshot().inviteGate.isUnlocked)
        service.setTesterFeedProgress(3)
        XCTAssertTrue(service.loadSnapshot().inviteGate.isUnlocked)
        service.setTesterFeedProgress(0)
        XCTAssertEqual(service.loadSnapshot().acceptedInviteCount, 0)
        XCTAssertNil(service.loadSnapshot().profile.feedUnlockedAt)

        service.setTesterPlan(.premiumAnnual, offer: .listPrice)
        XCTAssertEqual(service.loadSnapshot().entitlementState.plan, .premiumAnnual)
        XCTAssertNil(service.loadSnapshot().entitlementState.watchLimit)

        service.seedDemoCollection()
        XCTAssertEqual(service.loadSnapshot().watches.count, 3)

        service.deleteAccount()
        snapshot = service.loadSnapshot()
        XCTAssertTrue(snapshot.watches.isEmpty)
        XCTAssertEqual(snapshot.feedPosts.count, FeedSeed.posts().count)
        XCTAssertFalse(snapshot.inviteGate.isUnlocked)
        XCTAssertTrue(snapshot.blockedUsers.isEmpty)
        XCTAssertTrue(snapshot.reports.isEmpty)
        XCTAssertFalse(snapshot.onboarding.completed)
        XCTAssertEqual(snapshot.profile.displayName, "Collector")
        XCTAssertEqual(snapshot.acceptedInviteCount, 0)
        XCTAssertEqual(snapshot.entitlementState.plan, .free)
    }

    func testPreviewPostLimitIsThree() {
        XCTAssertEqual(FeedPreviewGate.previewPostLimit, 3)
    }

    func testLockedFeedKeepsThreePreviewPostsAndTeasesTheRest() {
        let posts = FeedSeed.posts(now: Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertGreaterThan(posts.count, FeedPreviewGate.previewPostLimit)

        let preview = FeedPreviewGate.previewPosts(posts, unlocked: false)
        let teaser = FeedPreviewGate.teaserPosts(posts, unlocked: false)

        XCTAssertEqual(preview.count, 3)
        XCTAssertEqual(preview.map(\.id), Array(posts.prefix(3)).map(\.id))
        XCTAssertEqual(teaser.map(\.id), Array(posts.dropFirst(3)).map(\.id))
        XCTAssertFalse(FeedPreviewGate.isUnlocked(friendsJoined: 2, requiredCount: 3))
    }

    func testUnlockedFeedShowsEveryPostAndDropsTheGate() {
        let posts = FeedSeed.posts(now: Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertTrue(FeedPreviewGate.isUnlocked(friendsJoined: 3, requiredCount: 3))
        XCTAssertEqual(
            FeedPreviewGate.previewPosts(posts, unlocked: true).map(\.id),
            posts.map(\.id)
        )
        XCTAssertTrue(FeedPreviewGate.teaserPosts(posts, unlocked: true).isEmpty)
        XCTAssertFalse(
            FeedPreviewGate.shouldPresentOverlay(
                unlocked: true,
                scrolledPastPreview: true,
                dismissedUntilPreviewLeaves: false
            )
        )
    }

    func testInviteOverlayWaitsUntilTheCollectorScrollsPastThePreview() {
        XCTAssertFalse(
            FeedPreviewGate.shouldPresentOverlay(
                unlocked: false,
                scrolledPastPreview: false,
                dismissedUntilPreviewLeaves: false
            )
        )
        XCTAssertTrue(
            FeedPreviewGate.shouldPresentOverlay(
                unlocked: false,
                scrolledPastPreview: true,
                dismissedUntilPreviewLeaves: false
            )
        )
        XCTAssertFalse(
            FeedPreviewGate.shouldPresentOverlay(
                unlocked: false,
                scrolledPastPreview: true,
                dismissedUntilPreviewLeaves: true
            )
        )
        XCTAssertFalse(
            FeedPreviewGate.shouldPresentOverlay(
                unlocked: false,
                scrolledPastPreview: true,
                dismissedUntilPreviewLeaves: false,
                tabActive: false
            )
        )
        XCTAssertTrue(FeedPreviewGate.shouldRefreshPreviewTrigger(overlayVisible: false))
        XCTAssertFalse(FeedPreviewGate.shouldRefreshPreviewTrigger(overlayVisible: true))
    }

    func testLockedStoreSeedsPreviewPostsAndKeepsComposeLocked() throws {
        let service = LocalWatchAppService(directory: directory)
        let snapshot = service.loadSnapshot()
        XCTAssertFalse(snapshot.inviteGate.isUnlocked)
        XCTAssertEqual(snapshot.acceptedInviteCount, 0)
        XCTAssertEqual(snapshot.feedPosts.count, FeedSeed.posts().count)
        XCTAssertEqual(
            FeedPreviewGate.previewPosts(snapshot.feedPosts, unlocked: false).count,
            FeedPreviewGate.previewPostLimit
        )

        XCTAssertThrowsError(
            try service.createFeedPost(
                FeedPostDraft(
                    watchID: nil,
                    watchName: "Rolex Submariner",
                    artworkStyle: .submariner,
                    photoData: nil,
                    caption: "Locked compose",
                    ratingTenths: 80
                )
            )
        ) { error in
            XCTAssertEqual(error as? LocalStoreError, .feedLocked)
        }

        service.setTesterFeedProgress(3)
        let unlocked = service.loadSnapshot()
        XCTAssertTrue(unlocked.inviteGate.isUnlocked)
        XCTAssertEqual(
            FeedPreviewGate.previewPosts(unlocked.feedPosts, unlocked: true).count,
            unlocked.feedPosts.count
        )
        XCTAssertTrue(FeedPreviewGate.teaserPosts(unlocked.feedPosts, unlocked: true).isEmpty)
    }

    func testCollectorPassPyramidDisplaysFriendTwoApexFriendOneFriendThree() {
        XCTAssertEqual(
            CollectorPassSlot.pyramidDisplayOrder,
            [.friend2, .friend1, .friend3]
        )
        XCTAssertEqual(CollectorPassSlot.pyramidDisplayOrder.map(\.label), ["Friend 2", "Friend 1", "Friend 3"])
        XCTAssertTrue(CollectorPassSlot.friend1.isApex)
        XCTAssertFalse(CollectorPassSlot.friend2.isApex)
        XCTAssertFalse(CollectorPassSlot.friend3.isApex)
        XCTAssertEqual(CollectorPassSlot.pyramidDisplayOrder[1], .friend1)
    }

    func testCollectorPassSlotsFillApexFirstThenLeftThenRight() {
        XCTAssertEqual(CollectorPassSlot.fillOrder, [.friend1, .friend2, .friend3])
        XCTAssertEqual(CollectorPassSlot.joinedSlots(joinedCount: 0), [])
        XCTAssertEqual(CollectorPassSlot.joinedSlots(joinedCount: 1), [.friend1])
        XCTAssertEqual(CollectorPassSlot.joinedSlots(joinedCount: 2), [.friend1, .friend2])
        XCTAssertEqual(CollectorPassSlot.joinedSlots(joinedCount: 3), [.friend1, .friend2, .friend3])

        XCTAssertFalse(CollectorPassSlot.friend1.isJoined(joinedCount: 0))
        XCTAssertTrue(CollectorPassSlot.friend1.isJoined(joinedCount: 1))
        XCTAssertFalse(CollectorPassSlot.friend2.isJoined(joinedCount: 1))
        XCTAssertFalse(CollectorPassSlot.friend3.isJoined(joinedCount: 1))

        XCTAssertTrue(CollectorPassSlot.friend1.isJoined(joinedCount: 2))
        XCTAssertTrue(CollectorPassSlot.friend2.isJoined(joinedCount: 2))
        XCTAssertFalse(CollectorPassSlot.friend3.isJoined(joinedCount: 2))

        XCTAssertTrue(CollectorPassSlot.friend1.isJoined(joinedCount: 3))
        XCTAssertTrue(CollectorPassSlot.friend2.isJoined(joinedCount: 3))
        XCTAssertTrue(CollectorPassSlot.friend3.isJoined(joinedCount: 3))
    }

    func testCollectorPassTrayCopyAndNeutralSurfaceTokens() {
        XCTAssertEqual(CollectorPassTray.title, "Unlock the Feed")
        XCTAssertEqual(CollectorPassTray.subtitle, "Invite 3 collector friends to join TimeBox.")
        XCTAssertEqual(CollectorPassTray.redeemTitle, "Redeem a friend's code")
        XCTAssertEqual(CollectorPassTray.shareTitle, "Share invite")
        XCTAssertEqual(AppTheme.InviteTray.darkSurfaceHex, 0x111212)
        XCTAssertEqual(AppTheme.InviteTray.lightSurfaceHex, 0xFFFFFF)
        XCTAssertEqual(AppTheme.InviteTray.topRadius, 28, accuracy: 0.001)
        XCTAssertEqual(AppTheme.InviteTray.slotRadius, 14, accuracy: 0.001)
        XCTAssertEqual(AppTheme.InviteTray.apexLift, 13, accuracy: 0.001)
        XCTAssertEqual(AppTheme.InviteTray.shareHeight, 48, accuracy: 0.001)
        XCTAssertEqual(AppTheme.InviteTray.shareRadius, 14, accuracy: 0.001)
        XCTAssertEqual(AppTheme.InviteTray.shareFillDarkHex, 0xFFFFFF)
        XCTAssertEqual(AppTheme.InviteTray.shareInkDarkHex, 0x0B0C0C)
        XCTAssertGreaterThan(AppTheme.InviteTray.apexSlotHeight, AppTheme.InviteTray.flankSlotHeight)
        XCTAssertEqual(CustomPopupStyle.tray.hugsContent, false)
    }
}
