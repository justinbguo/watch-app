import XCTest
@testable import WatchApp

@MainActor
final class FeedSyncTests: XCTestCase {
    private var directories: [URL] = []

    override func tearDown() async throws {
        directories.forEach { try? FileManager.default.removeItem(at: $0) }
    }

    func testLocalWriteStaysInstantWhenTheServerIsOffline() async throws {
        let server = FakeFeedServer()
        let phone = makeDevice(server)
        await server.setOffline(true)
        phone.service.setTesterFeedProgress(3)
        let post = try phone.service.createFeedPost(
            FeedPostDraft(caption: "Offline take", ratingTenths: 80, allowsWhileLocked: false)
        )
        XCTAssertEqual(phone.store.feedPosts.contains(where: { $0.id == post.id }), true)
        let outcome = await phone.sync.sync()
        XCTAssertEqual(outcome, .offline)
        XCTAssertTrue(phone.store.feedPosts.contains(where: { $0.id == post.id }))
    }

    func testAnIdleAppSyncsOnceAndAnEditSyncsOnceMore() async throws {
        let server = FakeFeedServer()
        let phone = makeDevice(server, debounce: 0.1)
        phone.sync.onEvent = { [service = phone.service] name, properties in
            service.track(AnalyticsEvent(name: name, properties: properties))
        }
        phone.sync.start()
        try await Task.sleep(for: .seconds(3))
        let idle = await server.gateRequests
        XCTAssertEqual(idle, 1)

        phone.service.setShowsCollectionValue(false)
        try await Task.sleep(for: .seconds(3))
        let afterEdit = await server.gateRequests
        XCTAssertEqual(afterEdit, 2)
    }

    func testAnEditDuringASyncStillReachesTheServer() async throws {
        let server = FakeFeedServer()
        let phone = makeDevice(server, debounce: 0.1)
        await server.setGate(accepted: 3, unlocked: true, code: "minecode1234")
        try await expectSynced(phone)
        phone.sync.start()
        try await Task.sleep(for: .seconds(1))
        await server.setGateDelay(.seconds(1))
        async let running = phone.sync.sync()
        try await Task.sleep(for: .milliseconds(300))
        let post = try phone.service.createFeedPost(FeedPostDraft(caption: "Mid-sync", ratingTenths: 80))
        _ = await running
        try await Task.sleep(for: .seconds(2))
        let uploaded = await server.post(id: post.id)
        XCTAssertEqual(uploaded?.description, "Mid-sync")
    }

    func testUnlockFollowsTheServerInviteGate() async throws {
        let server = FakeFeedServer()
        let phone = makeDevice(server)
        await server.setGate(accepted: 2, unlocked: false, code: "abc123def456")
        try await expectSynced(phone)
        XCTAssertEqual(phone.store.profile.inviteCode, "abc123def456")
        XCTAssertEqual(phone.store.inviteGate.acceptedCount, 2)
        XCTAssertNil(phone.store.profile.feedUnlockedAt)
        XCTAssertTrue(phone.store.feedSync.usesServerGate)

        await server.setGate(accepted: 3, unlocked: true, code: "abc123def456")
        try await expectSynced(phone)
        XCTAssertEqual(phone.store.inviteGate.acceptedCount, 3)
        XCTAssertNotNil(phone.store.profile.feedUnlockedAt)
    }

    func testPaidServerUnlockDoesNotStampTheInviteUnlock() async throws {
        let server = FakeFeedServer()
        let phone = makeDevice(server)
        await server.setGate(accepted: 0, unlocked: true, code: "paidcode1234")
        try await expectSynced(phone)
        XCTAssertEqual(phone.store.inviteGate.acceptedCount, 0)
        XCTAssertNil(phone.store.profile.feedUnlockedAt)
        XCTAssertTrue(phone.store.isFeedUnlocked)

        phone.service.setTesterPlan(.free, offer: .listPrice)
        XCTAssertFalse(phone.store.isFeedUnlocked)
    }

    func testRedeemingAFriendCodeDoesNotUnlockUntilThreeFriendsJoin() async throws {
        let server = FakeFeedServer()
        let phone = makeDevice(server)
        await server.setGate(accepted: 0, unlocked: false, code: "minecode1234")
        try await expectSynced(phone)

        _ = try phone.service.redeemFriendCode("friend-one")
        XCTAssertEqual(phone.store.inviteGate.acceptedCount, 0)
        XCTAssertNil(phone.store.profile.feedUnlockedAt)

        try await expectSynced(phone)
        let redeemed = await server.redeemedCodes()
        XCTAssertEqual(redeemed, ["friend-one"])
        XCTAssertNil(phone.store.profile.feedUnlockedAt)
    }

    func testPostLikeCommentReportAndBlockReachTheServer() async throws {
        let server = FakeFeedServer()
        let phone = makeDevice(server)
        await server.setGate(accepted: 3, unlocked: true, code: "minecode1234")
        try await expectSynced(phone)

        let post = try phone.service.createFeedPost(
            FeedPostDraft(caption: "Live take", ratingTenths: 90)
        )
        _ = try phone.service.toggleLike(postID: post.id)
        _ = try phone.service.addComment(postID: post.id, replyingTo: nil, body: "Sharp.")
        _ = try phone.service.reportContent(ReportTarget(type: .post, id: post.id), reason: "Spam or scam", details: nil)
        try phone.service.blockUser(blockedID: FeedSeed.mayaID, displayName: "Maya Chen", handle: "@maya.wrist")
        try await expectSynced(phone)

        let uploaded = await server.post(id: post.id)
        XCTAssertEqual(uploaded?.description, "Live take")
        let liked = await server.isLiked(post.id)
        let commentCount = await server.commentCount()
        let reportCount = await server.reportCount()
        let blocked = await server.isBlocked(FeedSeed.mayaID)
        XCTAssertTrue(liked)
        XCTAssertEqual(commentCount, 1)
        XCTAssertEqual(reportCount, 1)
        XCTAssertTrue(blocked)
    }

    func testRemotePreviewPostsReplaceLocalSeedsWhenTheServerHasTakes() async throws {
        let server = FakeFeedServer()
        let phone = makeDevice(server)
        await server.setGate(accepted: 0, unlocked: false, code: "minecode1234")
        let remote = RemoteFeedPost(
            id: UUID(),
            authorID: UUID(),
            authorDisplayName: "Riley",
            authorHandle: "@riley",
            watchID: nil,
            wishlistItemID: nil,
            watchName: "Cartier Santos",
            artworkStyle: "santos",
            imageURL: nil,
            photoPath: "author/shot.jpg",
            rating: 9,
            ratingTenths: 90,
            description: "A real preview take.",
            likeCount: 2,
            commentCount: 0,
            likedByMe: false,
            createdAt: Date(),
            updatedAt: Date(),
            isFeedUnlocked: false
        )
        await server.setFeed([remote])
        try await expectSynced(phone)
        XCTAssertTrue(phone.store.feedPosts.contains(where: { $0.id == remote.id }))
        XCTAssertFalse(phone.store.feedPosts.contains(where: { $0.id == FeedSeed.mayaPostID }))
    }

    func testWristShotUploadsThroughTheSignedGrant() async throws {
        let server = FakeFeedServer()
        let phone = makeDevice(server)
        await server.setGate(accepted: 3, unlocked: true, code: "minecode1234")
        try await expectSynced(phone)

        let image = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40)).image { context in
            UIColor.black.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 40, height: 40))
        }
        let jpeg = try XCTUnwrap(image.jpegData(compressionQuality: 0.9))
        let post = try phone.service.createFeedPost(
            FeedPostDraft(photoData: jpeg, caption: "Wrist", ratingTenths: 70)
        )
        try await expectSynced(phone)
        let uploaded = await server.post(id: post.id)
        XCTAssertEqual(uploaded?.photoPath?.contains("/"), true)
        let uploadedCount = await server.uploadedPhotoCount()
        XCTAssertEqual(uploadedCount, 1)
    }

    private func expectSynced(_ device: Device) async throws {
        let outcome = await device.sync.sync()
        XCTAssertEqual(outcome, .synced)
    }

    private func makeDevice(_ server: FakeFeedServer, debounce: TimeInterval = 60) -> Device {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        directories.append(directory)
        let service = LocalWatchAppService(directory: directory, resetOnLaunch: true)
        service.setTesterPlan(.standardAnnual, offer: .listPrice)
        let sync = FeedSync(cache: service, remote: server, debounce: debounce) {
            CloudSyncAccount(userID: server.userID, isAnonymous: true)
        }
        return Device(service: service, sync: sync)
    }

    private struct Device {
        let service: LocalWatchAppService
        let sync: FeedSync
        var store: LocalStore { service.syncStore }
    }
}

private actor FakeFeedServer: FeedSyncRemote {
    let userID = UUID()
    private var offline = false
    private(set) var gateRequests = 0
    private var gateDelay: Duration = .zero
    private var gate = RemoteInviteGate(
        inviteCode: "localcode",
        acceptedCount: 0,
        feedUnlocked: false,
        feedUnlockedAt: nil,
        invitees: []
    )
    private var posts: [UUID: RemoteFeedPost] = [:]
    private var comments: [RemoteFeedComment] = []
    private var likes: Set<UUID> = []
    private var reports: [ContentReport] = []
    private var blocks: Set<UUID> = []
    private var redeemed: [String] = []
    private var photos: [String: Data] = [:]

    func setOffline(_ value: Bool) { offline = value }
    func setGateDelay(_ delay: Duration) { gateDelay = delay }
    func setGate(accepted: Int, unlocked: Bool, code: String) {
        gate = RemoteInviteGate(
            inviteCode: code,
            acceptedCount: accepted,
            feedUnlocked: unlocked,
            // The server stamps feed_unlocked_at only after three friends join.
            // A paid unlock leaves that timestamp empty.
            feedUnlockedAt: accepted >= 3 ? Date() : nil,
            invitees: (0..<accepted).map { index in
                RemoteInvitee(inviteeID: UUID(), displayName: "Friend \(index + 1)", handle: "@friend\(index + 1)", acceptedAt: Date())
            }
        )
    }
    func setFeed(_ rows: [RemoteFeedPost]) {
        posts = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0) })
    }
    func redeemedCodes() -> [String] { redeemed }
    func post(id: UUID) -> RemoteFeedPost? { posts[id] }
    func isLiked(_ id: UUID) -> Bool { likes.contains(id) }
    func commentCount() -> Int { comments.count }
    func reportCount() -> Int { reports.count }
    func isBlocked(_ id: UUID) -> Bool { blocks.contains(id) }
    func uploadedPhotoCount() -> Int { photos.count }

    func fetchInviteGate() async throws -> RemoteInviteGate {
        try checkOnline()
        gateRequests += 1
        try await Task.sleep(for: gateDelay)
        return gate
    }

    func redeemInviteCode(_ code: String) async throws -> RemoteInviteRedemption {
        try checkOnline()
        redeemed.append(InviteGateState.normalizedCode(code))
        return RemoteInviteRedemption(
            inviteID: UUID(),
            inviterID: UUID(),
            inviterDisplayName: "Friend",
            acceptedCount: 1,
            feedUnlocked: false
        )
    }

    func fetchFeed(section: String, limit: Int) async throws -> [RemoteFeedPost] {
        try checkOnline()
        return Array(posts.values.prefix(limit))
    }

    func fetchComments(postIDs: [UUID]) async throws -> [RemoteFeedComment] {
        try checkOnline()
        return comments.filter { postIDs.contains($0.postID) }
    }

    func insertFeedPost(_ post: FeedPost, photoPath: String?) async throws -> FeedPost {
        try checkOnline()
        var remote = RemoteFeedPost(
            id: post.id,
            authorID: userID,
            authorDisplayName: post.resolvedAuthorName,
            authorHandle: post.authorHandle,
            watchID: post.watchID,
            wishlistItemID: post.wishlistItemID,
            watchName: post.watchName,
            artworkStyle: post.artworkStyle?.rawValue,
            imageURL: post.imageURL,
            photoPath: photoPath,
            rating: post.rating,
            ratingTenths: post.ratingTenths,
            description: post.description,
            likeCount: post.likeCount,
            commentCount: 0,
            likedByMe: post.likedByMe,
            createdAt: post.createdAt,
            updatedAt: post.updatedAt,
            isFeedUnlocked: gate.feedUnlocked
        )
        posts[post.id] = remote
        var saved = post
        saved.photoPath = photoPath ?? post.photoPath
        saved.authorID = userID
        _ = remote
        return saved
    }

    func updateFeedPost(_ post: FeedPost, photoPath: String?) async throws {
        try checkOnline()
        posts[post.id]?.description = post.description
        posts[post.id]?.photoPath = photoPath
    }

    func deleteFeedPost(id: UUID) async throws {
        try checkOnline()
        posts[id] = nil
    }

    func setPostLike(postID: UUID, liked: Bool) async throws {
        try checkOnline()
        if liked { likes.insert(postID) } else { likes.remove(postID) }
        posts[postID]?.likedByMe = liked
    }

    func insertComment(_ comment: FeedComment) async throws {
        try checkOnline()
        comments.append(comment.asRemote())
    }

    func deleteComment(id: UUID) async throws {
        try checkOnline()
        comments.removeAll { $0.id == id }
    }

    func setCommentLike(commentID: UUID, liked: Bool) async throws {
        try checkOnline()
        if let index = comments.firstIndex(where: { $0.id == commentID }) {
            comments[index].likedByMe = liked
        }
    }

    func insertReport(_ report: ContentReport) async throws {
        try checkOnline()
        reports.append(report)
    }

    func insertBlock(_ block: BlockedUser) async throws {
        try checkOnline()
        blocks.insert(block.blockedID)
    }

    func deleteBlock(blockedID: UUID) async throws {
        try checkOnline()
        blocks.remove(blockedID)
    }

    func fetchBlocks() async throws -> [UserBlock] {
        try checkOnline()
        return blocks.map { UserBlock(blockerID: userID, blockedID: $0, createdAt: Date()) }
    }

    func setFollowing(followeeID: UUID, following: Bool) async throws { try checkOnline() }
    func fetchFollowing() async throws -> [Follow] {
        try checkOnline()
        return []
    }

    func logWear(watchID: UUID, wornOn: Date, note: String?, photoPath: String?) async throws -> UUID {
        try checkOnline()
        return UUID()
    }

    func postWearToFeed(wearLogID: UUID) async throws -> FeedPost {
        try checkOnline()
        throw SupabaseBackendError(statusCode: 400, code: "unused", message: "unused", requestID: nil)
    }

    func uploadFeedPhoto(_ photo: PreparedFeedPhoto) async throws -> String {
        try checkOnline()
        let path = "\(userID.uuidString.lowercased())/\(UUID().uuidString.lowercased()).jpg"
        photos[path] = photo.data
        return path
    }

    func downloadFeedPhoto(path: String) async throws -> Data {
        try checkOnline()
        guard let data = photos[path] else {
            throw SupabaseBackendError(statusCode: 404, code: "not_found", message: "missing", requestID: nil)
        }
        return data
    }

    private func checkOnline() throws {
        if offline { throw URLError(.notConnectedToInternet) }
    }
}

private extension FeedComment {
    func asRemote() -> RemoteFeedComment {
        RemoteFeedComment(
            id: id,
            postID: postID,
            parentID: parentID,
            authorID: author.id,
            authorDisplayName: author.displayName,
            authorHandle: author.handle,
            body: body,
            likeCount: likeCount,
            likedByMe: likedByMe,
            createdAt: createdAt
        )
    }
}
