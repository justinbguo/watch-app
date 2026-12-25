import XCTest
@testable import WatchApp

final class FeedSocialTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WatchAppSocial-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private func unlockedService() -> LocalWatchAppService {
        let service = LocalWatchAppService(directory: directory)
        LocalStoreMutations.testerInviteeIDs.prefix(3).forEach { _ = service.redeemInvite(inviteeID: $0) }
        return service
    }

    // MARK: - Posts

    func testWishlistPostKeepsItsWatchAndNeedsNoRating() throws {
        let service = unlockedService()
        let item = try service.addWishlistItem(
            WishlistDraft(
                brand: "Cartier", model: "Santos Medium", reference: "WSSA0029",
                estimatedPriceCents: nil, notes: nil, artworkStyle: .generic, catalogID: nil
            )
        )
        let post = try service.createFeedPost(FeedPostDraft(wishlistItemID: item.id, caption: "Next one."))
        XCTAssertEqual(post.wishlistItemID, item.id)
        XCTAssertNil(post.watchID)
        XCTAssertEqual(post.watchName, item.displayName)
        XCTAssertNil(post.rating)
        XCTAssertNil(post.ratingLabel)

        XCTAssertThrowsError(
            try service.createFeedPost(FeedPostDraft(wishlistItemID: UUID(), caption: "Gone."))
        ) { XCTAssertEqual($0 as? LocalStoreError, .watchNotFound) }
    }

    // MARK: - Comments

    func testSeededCommentsBelongToSeededPostsAndReadInOrder() {
        let snapshot = LocalWatchAppService(directory: directory).loadSnapshot()
        let postIDs = Set(snapshot.feedPosts.map(\.id))
        XCTAssertFalse(snapshot.comments.isEmpty)
        XCTAssertTrue(snapshot.comments.allSatisfy { postIDs.contains($0.postID) && $0.createdAt <= Date() })

        let threads = CommentThread.threads(from: snapshot.comments.filter { $0.postID == FeedSeed.mayaPostID })
        XCTAssertEqual(threads.map(\.replies.count), [3, 0])
        XCTAssertEqual(threads[0].visibleReplies(expanded: false).count, 2)
        XCTAssertEqual(threads[0].visibleReplies(expanded: true).count, 3)
        XCTAssertEqual(threads[0].replies.map(\.createdAt), threads[0].replies.map(\.createdAt).sorted())
    }

    func testStoreSavedBeforeCommentsExistedGetsSeededComments() throws {
        var old = LocalStore.fresh()
        LocalStoreMutations.seedFeedIfNeeded(in: &old)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as? [String: Any])
        ["comments", "commentsSeeded", "notifications"].forEach { json[$0] = nil }

        var decoded = try JSONDecoder().decode(LocalStore.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertTrue(decoded.comments.isEmpty)
        LocalStoreMutations.seedFeedIfNeeded(in: &decoded)
        let count = decoded.comments.count
        XCTAssertGreaterThan(count, 0)
        LocalStoreMutations.seedFeedIfNeeded(in: &decoded)
        XCTAssertEqual(decoded.comments.count, count)
    }

    func testCommentingNeedsAnUnlockedFeed() throws {
        let service = LocalWatchAppService(directory: directory)
        XCTAssertThrowsError(
            try service.addComment(postID: FeedSeed.mayaPostID, replyingTo: nil, body: "Hello")
        ) { XCTAssertEqual($0 as? LocalStoreError, .feedLocked) }
    }

    func testCommentTrimsPersistsAndTracks() throws {
        let service = unlockedService()
        let comment = try service.addComment(
            postID: FeedSeed.mayaPostID, replyingTo: nil, body: "  Great dial @maya.wrist  \n"
        )
        XCTAssertEqual(comment.body, "Great dial @maya.wrist")
        XCTAssertNil(comment.parentID)
        let event = service.loadSnapshot().events.last
        XCTAssertEqual(event?.name, "comment_posted")
        XCTAssertEqual(event?.properties["mention_count"], "1")

        let reloaded = LocalWatchAppService(directory: directory).loadSnapshot()
        XCTAssertTrue(reloaded.comments.contains { $0.id == comment.id })
    }

    func testEmptyAndOverlongCommentsAreRejected() {
        let service = unlockedService()
        for body in ["  \n ", String(repeating: "a", count: FeedComment.characterLimit + 1)] {
            XCTAssertThrowsError(
                try service.addComment(postID: FeedSeed.mayaPostID, replyingTo: nil, body: body)
            ) { XCTAssertEqual($0 as? LocalStoreError, .invalidComment) }
        }
    }

    func testReplyToAReplyStaysInTheSameThread() throws {
        let service = unlockedService()
        let root = try service.addComment(postID: FeedSeed.mayaPostID, replyingTo: nil, body: "Root")
        let reply = try service.addComment(postID: FeedSeed.mayaPostID, replyingTo: root.id, body: "Reply")
        let nested = try service.addComment(postID: FeedSeed.mayaPostID, replyingTo: reply.id, body: "Nested")
        XCTAssertEqual(reply.parentID, root.id)
        XCTAssertEqual(nested.parentID, root.id)
        XCTAssertThrowsError(
            try service.addComment(postID: FeedSeed.julianPostID, replyingTo: root.id, body: "Wrong post")
        ) { XCTAssertEqual($0 as? LocalStoreError, .commentNotFound) }
    }

    func testDeletingMyCommentRemovesItsReplies() throws {
        let service = unlockedService()
        let before = service.loadSnapshot().comments.count
        let root = try service.addComment(postID: FeedSeed.mayaPostID, replyingTo: nil, body: "Root")
        _ = try service.addComment(postID: FeedSeed.mayaPostID, replyingTo: root.id, body: "Reply")
        try service.deleteComment(commentID: root.id)
        XCTAssertEqual(service.loadSnapshot().comments.count, before)
    }

    func testICannotDeleteSomeoneElsesComment() throws {
        let service = unlockedService()
        let theirs = try XCTUnwrap(service.loadSnapshot().comments.first)
        XCTAssertThrowsError(try service.deleteComment(commentID: theirs.id))
    }

    func testCommentLikeToggles() throws {
        let service = unlockedService()
        let comment = try XCTUnwrap(service.loadSnapshot().comments.first)
        XCTAssertEqual(try service.toggleCommentLike(commentID: comment.id).likeCount, comment.likeCount + 1)
        XCTAssertEqual(try service.toggleCommentLike(commentID: comment.id).likeCount, comment.likeCount)
    }

    func testBlockingHidesCommentsRepliesUnderThemAndNotifications() throws {
        let service = unlockedService()
        _ = service.simulateFeedActivity()
        _ = try service.blockUser(blockedID: FeedSeed.julianID, displayName: "Julian Park", handle: "@julian.collects")
        let snapshot = service.loadSnapshot()
        XCTAssertFalse(snapshot.comments.contains { $0.author.id == FeedSeed.julianID })
        XCTAssertFalse(snapshot.notifications.contains { $0.actor.id == FeedSeed.julianID })
        let visible = Set(snapshot.comments.map(\.id))
        XCTAssertTrue(snapshot.comments.allSatisfy { $0.parentID.map(visible.contains) ?? true })
    }

    func testRenameUpdatesMyExistingComments() throws {
        let service = unlockedService()
        let comment = try service.addComment(postID: FeedSeed.mayaPostID, replyingTo: nil, body: "Mine")
        service.updateProfile(displayName: "Sam", handle: "@sam.wears", bio: nil)
        let renamed = service.loadSnapshot().comments.first { $0.id == comment.id }
        XCTAssertEqual(renamed?.author.resolvedHandle, "@sam.wears")
    }

    // MARK: - Mentions

    func testMentionsFindHandlesAndIgnoreEmailsAndTrailingPeriods() {
        let text = "Ask @maya.wrist. Not me@example.com, but @Julian.Collects!"
        XCTAssertEqual(Mentions.matches(in: text).map(\.handle), ["@maya.wrist", "@julian.collects"])
        XCTAssertTrue(Mentions.matches(in: "just @ or @...").isEmpty)
    }

    func testMentionSuggestionsFilterAndPutParticipantsFirst() {
        let everyone = FeedSeed.profiles.map(\.collector)
        XCTAssertTrue(Mentions.suggestions(for: "hello", from: everyone, participants: []).isEmpty)
        XCTAssertEqual(
            Mentions.suggestions(for: "hi @", from: everyone, participants: [FeedSeed.noahID]).first?.id,
            FeedSeed.noahID
        )
        XCTAssertEqual(
            Mentions.suggestions(for: "hi @chen", from: everyone, participants: []).map(\.id),
            [FeedSeed.mayaID]
        )
        XCTAssertEqual(Mentions.completing("hi @ma", with: "@maya.wrist"), "hi @maya.wrist ")
    }

    // MARK: - Notifications

    func testSimulatedActivityNotifiesAndMarksRead() throws {
        let service = unlockedService()
        XCTAssertEqual(service.simulateFeedActivity().map(\.kind), [.mention])

        _ = try service.addComment(postID: FeedSeed.mayaPostID, replyingTo: nil, body: "Mine")
        XCTAssertEqual(service.simulateFeedActivity().map(\.kind), [.reply])

        _ = try service.createFeedPost(FeedPostDraft(watchName: "Seiko SKX007", caption: "Mine"))
        XCTAssertEqual(service.simulateFeedActivity().map(\.kind), [.like, .comment, .reply])

        let snapshot = service.loadSnapshot()
        XCTAssertTrue(snapshot.notifications.allSatisfy { !$0.isRead })
        XCTAssertEqual(snapshot.notifications.map(\.createdAt), snapshot.notifications.map(\.createdAt).sorted(by: >))
        let commentIDs = Set(snapshot.comments.map(\.id))
        XCTAssertTrue(snapshot.notifications.compactMap(\.commentID).allSatisfy(commentIDs.contains))

        service.markNotificationsRead()
        XCTAssertTrue(service.loadSnapshot().notifications.allSatisfy(\.isRead))
    }

    // MARK: - Gate

    func testLockedFeedOpensOnlyPreviewPostsAndMyOwn() {
        let posts = FeedSeed.posts(now: Date())
        let openable = FeedPreviewGate.openablePosts(posts, unlocked: false, viewerID: UUID())
        XCTAssertEqual(openable.map(\.id), posts.prefix(3).map(\.id))
        XCTAssertEqual(
            FeedPreviewGate.openablePosts(posts, unlocked: false, viewerID: FeedSeed.noahID).count, 4
        )
        XCTAssertEqual(FeedPreviewGate.openablePosts(posts, unlocked: true, viewerID: UUID()).count, posts.count)
    }

    func testWallPresentsAtTheSameDistanceEveryTime() {
        var wall = FeedGateWall()
        XCTAssertFalse(wall.shouldPresent(offset: 400, distanceToEnd: 49))
        XCTAssertTrue(wall.shouldPresent(offset: 401, distanceToEnd: 48))
        XCTAssertTrue(wall.shouldPresent(offset: 900, distanceToEnd: 0), "A fast flick that skips the threshold still presents")
    }

    func testWallStaysClosedAfterDismissUntilRearmedOrPulled() {
        var wall = FeedGateWall()
        wall.dismiss()
        XCTAssertFalse(wall.shouldPresent(offset: 400, distanceToEnd: 0))
        XCTAssertTrue(wall.shouldPresent(offset: 440, distanceToEnd: -32), "Pulling past the end presents again")
        XCTAssertFalse(wall.shouldPresent(offset: 280, distanceToEnd: 121))
        XCTAssertTrue(wall.shouldPresent(offset: 400, distanceToEnd: 40), "Scrolling back re-arms the wall")
    }

    func testWallIgnoresAShortFeedUntilTheCollectorScrolls() {
        var wall = FeedGateWall()
        XCTAssertFalse(wall.shouldPresent(offset: 0, distanceToEnd: -200))
        XCTAssertTrue(wall.shouldPresent(offset: 20, distanceToEnd: -220))
    }

    // MARK: - Collectors

    @MainActor
    func testSeedCollectorsShareNoHandlesAndProfilesResolve() {
        let handles = FeedSeed.profiles.map(\.collector.resolvedHandle)
        XCTAssertEqual(Set(handles).count, handles.count)

        let state = AppState(service: LocalWatchAppService(directory: directory))
        XCTAssertEqual(state.collector(handle: "@Maya.Wrist")?.id, FeedSeed.mayaID)
        XCTAssertFalse(state.isHandleAvailable("maya.wrist"))
        XCTAssertTrue(state.isHandleAvailable("@someone.new"))
        XCTAssertNotNil(state.collectorProfile(id: state.profile.id))
        XCTAssertNil(state.collectorProfile(id: UUID()))
    }

    @MainActor
    func testSimulatedFriendsUnlockTheFeedOneAtATime() {
        let state = AppState(service: LocalWatchAppService(directory: directory))
        for expected in 1...3 {
            XCTAssertFalse(state.isFeedUnlocked)
            state.simulateFriendJoined()
            XCTAssertEqual(state.acceptedInviteCount, expected)
        }
        XCTAssertTrue(state.isFeedUnlocked)
    }
}
