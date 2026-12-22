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

    func testLockedFeedSeedsPreviewPostsWithoutUnlocking() {
        let service = LocalWatchAppService(directory: directory)
        let snapshot = service.loadSnapshot()
        XCTAssertEqual(FeedPreviewGate.previewPostLimit, 3)
        XCTAssertFalse(snapshot.inviteGate.isUnlocked)
        XCTAssertFalse(FeedPreviewGate.isUnlocked(friendsJoined: snapshot.acceptedInviteCount))
        XCTAssertEqual(snapshot.feedPosts.count, FeedSeed.posts().count)
        XCTAssertGreaterThan(snapshot.feedPosts.count, FeedPreviewGate.previewPostLimit)

        let preview = FeedPreviewGate.previewPosts(from: snapshot.feedPosts, isUnlocked: false)
        let teaser = FeedPreviewGate.teaserPosts(from: snapshot.feedPosts, isUnlocked: false)
        XCTAssertEqual(preview.count, FeedPreviewGate.previewPostLimit)
        XCTAssertEqual(teaser.count, snapshot.feedPosts.count - FeedPreviewGate.previewPostLimit)
        XCTAssertEqual(preview.map(\.id), Array(snapshot.feedPosts.prefix(3).map(\.id)))
        XCTAssertTrue(FeedPreviewGate.shouldPresentInvitePopup(isUnlocked: false, scrolledPastPreview: true))
        XCTAssertFalse(FeedPreviewGate.shouldPresentInvitePopup(isUnlocked: false, scrolledPastPreview: false))
        XCTAssertFalse(FeedPreviewGate.shouldPresentInvitePopup(isUnlocked: true, scrolledPastPreview: true))
    }

    func testUnlockingFeedShowsEveryPostAndClearsThePreviewGate() {
        let service = LocalWatchAppService(directory: directory)
        service.setTesterFeedProgress(2)
        XCTAssertFalse(service.loadSnapshot().inviteGate.isUnlocked)
        XCTAssertEqual(
            FeedPreviewGate.previewPosts(from: service.loadSnapshot().feedPosts, isUnlocked: false).count,
            3
        )

        service.setTesterFeedProgress(3)
        let snapshot = service.loadSnapshot()
        XCTAssertTrue(snapshot.inviteGate.isUnlocked)
        XCTAssertTrue(FeedPreviewGate.isUnlocked(friendsJoined: snapshot.acceptedInviteCount))
        XCTAssertEqual(
            FeedPreviewGate.previewPosts(from: snapshot.feedPosts, isUnlocked: true).count,
            snapshot.feedPosts.count
        )
        XCTAssertTrue(FeedPreviewGate.teaserPosts(from: snapshot.feedPosts, isUnlocked: true).isEmpty)
        XCTAssertFalse(FeedPreviewGate.shouldPresentInvitePopup(isUnlocked: true, scrolledPastPreview: true))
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
}
