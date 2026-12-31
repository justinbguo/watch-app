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

    func testEditedPostKeepsItsLikesAndCommentsAndUpdatesTheRest() throws {
        let service = unlockedService()
        let post = try service.createFeedPost(FeedPostDraft(watchName: "Seiko SKX007", caption: "Mine", ratingTenths: 80))
        _ = try service.addComment(postID: post.id, replyingTo: nil, body: "Note")
        _ = try service.toggleLike(postID: post.id)

        let edited = try service.updateFeedPost(
            id: post.id,
            with: FeedPostDraft(watchName: "Seiko SKX007", caption: "  Better  ", ratingTenths: nil)
        )
        XCTAssertEqual(edited.description, "Better")
        XCTAssertNil(edited.ratingTenths)
        XCTAssertNil(edited.rating)
        XCTAssertEqual(edited.likeCount, 1)
        XCTAssertEqual(edited.createdAt, post.createdAt)
        XCTAssertEqual(service.loadSnapshot().comments.filter { $0.postID == post.id }.count, 1)

        XCTAssertThrowsError(try service.updateFeedPost(id: post.id, with: FeedPostDraft(caption: " "))) {
            XCTAssertEqual($0 as? LocalStoreError, .invalidFeedPost)
        }
    }

    func testOnlyTheAuthorCanEditOrDeleteAPost() {
        let service = unlockedService()
        XCTAssertThrowsError(
            try service.updateFeedPost(id: FeedSeed.mayaPostID, with: FeedPostDraft(caption: "Not mine"))
        ) { XCTAssertEqual($0 as? LocalStoreError, .postNotFound) }
        XCTAssertThrowsError(try service.deleteFeedPost(id: FeedSeed.mayaPostID)) {
            XCTAssertEqual($0 as? LocalStoreError, .postNotFound)
        }
        XCTAssertTrue(service.loadSnapshot().feedPosts.contains { $0.id == FeedSeed.mayaPostID })
    }

    func testDeletedPostTakesItsCommentsNotificationsAndPhoto() throws {
        let service = unlockedService()
        let post = try service.createFeedPost(FeedPostDraft(photoData: Data([1]), caption: "Mine"))
        let path = try XCTUnwrap(post.photoPath)
        _ = service.simulateFeedActivity()
        XCTAssertNotNil(service.photoData(path: path))

        try service.deleteFeedPost(id: post.id)
        let snapshot = service.loadSnapshot()
        XCTAssertFalse(snapshot.feedPosts.contains { $0.id == post.id })
        XCTAssertFalse(snapshot.comments.contains { $0.postID == post.id })
        XCTAssertFalse(snapshot.notifications.contains { $0.postID == post.id })
        XCTAssertNil(service.photoData(path: path))
    }

    func testEditedPhotoReplacesTheOldFileAndAKeptPhotoStays() throws {
        let service = unlockedService()
        let post = try service.createFeedPost(FeedPostDraft(photoData: Data([1]), caption: "Mine"))
        let first = try XCTUnwrap(post.photoPath)
        let kept = try service.updateFeedPost(id: post.id, with: FeedPostDraft(keptPhotoPath: first, caption: "Same"))
        XCTAssertEqual(kept.photoPath, first)
        XCTAssertNotNil(service.photoData(path: first))

        let swapped = try service.updateFeedPost(id: post.id, with: FeedPostDraft(photoData: Data([2]), caption: "New"))
        XCTAssertNil(service.photoData(path: first))
        XCTAssertEqual(service.photoData(path: try XCTUnwrap(swapped.photoPath)), Data([2]))
    }

    /// Runs with the Feed locked, because a wear can post before the unlock.
    func testWearAndItsPostStayInStepThroughEditsAndDelete() throws {
        let service = LocalWatchAppService(directory: directory)
        service.seedCollection(count: 1)
        let watch = try XCTUnwrap(service.loadSnapshot().watches.first)
        let entry = try service.logWear(watchID: watch.id, on: Date(), note: "Morning", photoData: Data([1]))
        let post = try service.postWear(entryID: entry.id)
        let path = try XCTUnwrap(post.photoPath)

        _ = try service.updateFeedPost(
            id: post.id,
            with: FeedPostDraft(watchID: watch.id, keptPhotoPath: path, caption: "Evening")
        )
        XCTAssertEqual(service.loadSnapshot().wearLogs.first?.note, "Evening")
        XCTAssertEqual(try service.postWear(entryID: entry.id).description, "Evening")

        try service.deleteFeedPost(id: post.id)
        let wear = try XCTUnwrap(service.loadSnapshot().wearLogs.first)
        XCTAssertNil(wear.feedPostID)
        XCTAssertNotNil(service.photoData(path: path), "The wear still shows this photo")
    }

    // MARK: - Leaderboard

    @MainActor
    func testLeaderboardRanksPublicTotals() throws {
        let service = LocalWatchAppService(directory: directory)
        let state = AppState(service: service)
        let me = state.profile.id
        XCTAssertFalse(state.leaderboard().contains { $0.id == me }, "An empty collection does not rank")

        service.seedDemoCollection()
        state.refresh()
        let entries = state.leaderboard()
        XCTAssertEqual(entries.map(\.rank), Array(1...entries.count))
        XCTAssertEqual(entries.map(\.collectionValueCents), entries.map(\.collectionValueCents).sorted(by: >))

        let mine = try XCTUnwrap(entries.first { $0.id == me })
        XCTAssertEqual(mine.watchCount, state.watches.count)
        let maya = try XCTUnwrap(entries.first { $0.id == FeedSeed.maya.id })
        XCTAssertEqual(maya.watchCount, state.collectorProfile(id: FeedSeed.maya.id)?.watches.count)

        state.setShowsCollectionValue(false)
        XCTAssertFalse(state.leaderboard().contains { $0.id == me }, "A hidden total does not rank")
        try state.blockUser(FeedSeed.maya)
        XCTAssertFalse(state.leaderboard().contains { $0.id == FeedSeed.maya.id })
    }

    // MARK: - Feed sections

    @MainActor
    func testFollowingShowsOnlyFollowedCollectors() throws {
        let state = AppState(service: LocalWatchAppService(directory: directory))
        let followed: Set = [FeedSeed.maya.id]
        XCTAssertEqual(FeedSection.forYou.posts(state.feedPosts, followedIDs: followed), state.feedPosts)
        let posts = FeedSection.following.posts(state.feedPosts, followedIDs: followed)
        XCTAssertFalse(posts.isEmpty)
        XCTAssertTrue(posts.allSatisfy { $0.authorID == FeedSeed.maya.id })
        XCTAssertTrue(FeedSection.following.posts(state.feedPosts, followedIDs: []).isEmpty)
    }

    // MARK: - Wearing today

    @MainActor
    func testProfileShowsOnlyTodaysWear() throws {
        let service = LocalWatchAppService(directory: directory)
        service.seedDemoCollection()
        let state = AppState(service: service)
        let me = state.profile.id
        let watch = try XCTUnwrap(state.watches.first)
        let yesterday = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: -1, to: Date()))
        _ = try service.logWear(watchID: watch.id, on: yesterday, note: "", photoData: nil)
        state.refresh()
        XCTAssertNil(state.collectorProfile(id: me)?.wearingToday)

        try state.logWearToday(watch: watch, note: "", postsToFeed: false)
        XCTAssertEqual(state.collectorProfile(id: me)?.wearingToday?.reference, watch.reference)
        XCTAssertNotNil(state.collectorProfile(id: FeedSeed.maya.id)?.wearingToday)
        XCTAssertNil(state.collectorProfile(id: FeedSeed.elena.id)?.wearingToday)
    }

    // MARK: - Collection value

    @MainActor
    func testCollectionValueIsPublicUntilHidden() {
        let service = LocalWatchAppService(directory: directory)
        let state = AppState(service: service)
        XCTAssertNil(state.collectorProfile(id: state.profile.id)?.collectionValueCents, "An empty collection has no total")
        XCTAssertGreaterThan(state.collectorProfile(id: FeedSeed.noahID)?.collectionValueCents ?? 0, 0)

        service.seedDemoCollection()
        state.refresh()
        XCTAssertEqual(state.collectorProfile(id: state.profile.id)?.collectionValueCents, state.collectionValueCents)

        state.setShowsCollectionValue(false)
        XCTAssertNil(state.collectorProfile(id: state.profile.id)?.collectionValueCents)
        XCTAssertFalse(LocalWatchAppService(directory: directory).loadSnapshot().profile.showCollectionValue, "Hiding must survive a relaunch")
    }

    func testOldStoresShowTheValueOnce() throws {
        var store = LocalStore.fresh()
        store.profile.showCollectionValue = false
        let saved = try JSONEncoder().encode(store)
        XCTAssertFalse(try JSONDecoder().decode(LocalStore.self, from: saved).profile.showCollectionValue)

        var old = try XCTUnwrap(JSONSerialization.jsonObject(with: saved) as? [String: Any])
        old["valueVisibilityMigrated"] = nil
        let data = try JSONSerialization.data(withJSONObject: old)
        XCTAssertTrue(try JSONDecoder().decode(LocalStore.self, from: data).profile.showCollectionValue)
    }

    // MARK: - Profile picture

    @MainActor
    func testAvatarReplacesItsFileAndRemovalClearsIt() throws {
        let service = LocalWatchAppService(directory: directory)
        let state = AppState(service: service)
        try state.setAvatar(try avatarJPEG(size: CGSize(width: 1200, height: 800)))
        let first = try XCTUnwrap(state.profile.avatarURL)
        XCTAssertEqual(state.avatarImage(for: state.profile.id)?.size, CGSize(width: 512, height: 512))
        XCTAssertNil(state.avatarImage(for: FeedSeed.noahID), "Your photo shows only on you")

        try state.setAvatar(try avatarJPEG(size: CGSize(width: 300, height: 900)))
        let second = try XCTUnwrap(state.profile.avatarURL)
        XCTAssertNil(service.photoData(path: first))
        XCTAssertNotNil(service.photoData(path: second))

        try state.setAvatar(nil)
        XCTAssertNil(state.profile.avatarURL)
        XCTAssertNil(state.avatarImage(for: state.profile.id))
        XCTAssertNil(service.photoData(path: second))
    }

    func testAvatarRejectsDataThatIsNotAnImage() {
        XCTAssertNil(AvatarPhoto.jpeg(from: Data([1, 2, 3])))
    }

    private func avatarJPEG(size: CGSize) throws -> Data {
        let source = UIGraphicsImageRenderer(size: size).pngData { context in
            UIColor.red.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        return try XCTUnwrap(AvatarPhoto.jpeg(from: source))
    }

    func testConditionKeepsASavedValueOutsideTheList() {
        XCTAssertEqual(WatchCondition.options(including: "excellent"), WatchCondition.standard)
        XCTAssertEqual(WatchCondition.options(including: "Polished"), ["Polished"] + WatchCondition.standard)
        XCTAssertEqual(WatchCondition.options(including: nil), WatchCondition.standard)
        XCTAssertEqual(WatchCondition.applyOwnerMultipliers(cents: 10_000, condition: "Good", hasBox: true, hasPapers: true), 9_936)
        XCTAssertEqual(WatchCondition.applyOwnerMultipliers(cents: 10_000, condition: "Excellent", hasBox: false, hasPapers: false), 10_000)
    }

    // MARK: - Follows

    @MainActor
    func testFollowAndUnfollowUpdateBothLists() throws {
        let state = AppState(service: LocalWatchAppService(directory: directory))
        let me = state.profile.id
        XCTAssertTrue(state.followList(.followers, of: me).isEmpty)
        XCTAssertTrue(state.followList(.following, of: me).isEmpty)

        try state.setFollowing(FeedSeed.noahID, true)
        try state.setFollowing(FeedSeed.noahID, true)
        XCTAssertTrue(state.isFollowing(FeedSeed.noahID))
        XCTAssertEqual(state.followList(.following, of: me).map(\.id), [FeedSeed.noahID])
        XCTAssertTrue(state.followList(.followers, of: FeedSeed.noahID).contains { $0.id == me })

        try state.setFollowing(FeedSeed.noahID, false)
        XCTAssertFalse(state.isFollowing(FeedSeed.noahID))
        XCTAssertThrowsError(try state.setFollowing(me, true))
    }

    @MainActor
    func testBlockEndsTheFollowInBothDirections() throws {
        let state = AppState(service: LocalWatchAppService(directory: directory))
        let me = state.profile.id
        XCTAssertEqual(state.simulateNewFollower()?.id, FeedSeed.mayaID)
        XCTAssertEqual(state.notifications.first?.kind, .follow)
        try state.setFollowing(FeedSeed.mayaID, true)

        try state.blockUser(FeedSeed.maya)
        XCTAssertTrue(state.followList(.followers, of: me).isEmpty)
        XCTAssertFalse(state.followList(.followers, of: FeedSeed.elenaID).contains { $0.id == FeedSeed.mayaID })
        XCTAssertThrowsError(try state.setFollowing(FeedSeed.mayaID, true))

        try state.unblockUser(blockedID: FeedSeed.mayaID)
        XCTAssertFalse(state.isFollowing(FeedSeed.mayaID))
        XCTAssertTrue(state.followList(.followers, of: me).isEmpty)
        XCTAssertTrue(state.followList(.followers, of: FeedSeed.elenaID).contains { $0.id == FeedSeed.mayaID })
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
        ["comments", "commentsSeeded", "notifications", "follows", "followsSeeded"].forEach { json[$0] = nil }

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

    func testReportReasonsEachHaveASymbol() {
        let reasons = Set(ContentReport.postReasons + ContentReport.collectorReasons)
        for reason in reasons {
            XCTAssertFalse(ContentReport.reasonSymbol(reason).isEmpty, reason)
        }
        XCTAssertEqual(ContentReport.reasonSymbol("Spam or scam"), "exclamationmark.shield")
        XCTAssertEqual(ContentReport.reasonSymbol("Something else"), "ellipsis.circle")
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

    @MainActor
    func testPaidPlanUnlocksTheFeedUntilThePlanLapses() throws {
        let service = LocalWatchAppService(directory: directory)
        let state = AppState(service: service)
        XCTAssertFalse(state.isFeedUnlocked)

        state.setTesterPlan(.standardAnnual)
        XCTAssertTrue(state.isFeedUnlocked)
        XCTAssertNil(state.profile.feedUnlockedAt)
        XCTAssertNoThrow(try state.createFeedPost(FeedPostDraft(caption: "Paid take", ratingTenths: 80)))
        XCTAssertTrue(state.collectorProfile(id: state.profile.id)?.isPaid == true)

        state.setTesterPlan(.lifetime)
        XCTAssertTrue(state.isFeedUnlocked)

        state.setTesterPlan(.free)
        XCTAssertFalse(state.isFeedUnlocked)
        XCTAssertThrowsError(
            try state.createFeedPost(FeedPostDraft(caption: "Lapsed take", ratingTenths: 80))
        ) { error in
            XCTAssertEqual(error as? LocalStoreError, .feedLocked)
        }
        XCTAssertFalse(state.collectorProfile(id: state.profile.id)?.isPaid == true)
    }
}
