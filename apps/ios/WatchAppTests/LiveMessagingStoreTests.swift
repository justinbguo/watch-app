import XCTest
@testable import WatchApp

final class LiveMessagingStoreTests: XCTestCase {
    private let me = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    private let peer = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
    private var cacheURL: URL!

    override func setUp() {
        super.setUp()
        cacheURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("messages-\(UUID().uuidString).json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: cacheURL)
        super.tearDown()
    }

    func testSendPersistsLocallyAndRetriesAfterFailure() async throws {
        let remote = FakeMessagingRemote(userID: me)
        remote.sendError = MessagingError.sendFailed
        let store = LiveMessagingStore(currentUserID: me, remote: remote, cacheURL: cacheURL)
        let thread = store.openOrCreateThread(
            for: MessageCollector(id: peer, displayName: "Bea", handle: "@bea"),
            watchContext: nil
        )

        let pending = try store.sendMessage(threadID: thread.id, body: "On the wrist", now: Date())
        XCTAssertEqual(pending.delivery, .pending)
        XCTAssertEqual(store.messages(in: thread.id).last?.body, "On the wrist")

        try await waitUntil { store.messages(in: thread.id).last?.delivery == .failed }
        XCTAssertEqual(store.messages(in: thread.id).last?.delivery, .failed)

        remote.sendError = nil
        store.retryFailedSends()
        try await waitUntil { store.messages(in: thread.id).contains(where: { $0.delivery == .sent && $0.body == "On the wrist" }) }
        XCTAssertEqual(store.messages(in: thread.id).filter { $0.body == "On the wrist" }.count, 1)
    }

    func testBlockedCollectorsLeaveTheInbox() {
        let remote = FakeMessagingRemote(userID: me)
        let store = LiveMessagingStore(currentUserID: me, remote: remote, cacheURL: cacheURL)
        _ = store.openOrCreateThread(
            for: MessageCollector(id: peer, displayName: "Bea", handle: "@bea"),
            watchContext: nil
        )
        XCTAssertEqual(store.threads().count, 1)
        store.setBlockedIDs([peer])
        XCTAssertTrue(store.threads().isEmpty)
        XCTAssertEqual(store.unreadCount(), 0)
    }

    func testInboxPullTracksUnreadAndHidesNothingUntilBlocked() async throws {
        let remote = FakeMessagingRemote(userID: me)
        let threadID = UUID()
        remote.inbox = [
            RemoteInboxThread.fixture(
                id: threadID,
                peerID: peer,
                unreadCount: 2,
                preview: "Saturday?"
            )
        ]
        remote.messages[threadID] = [
            DirectMessage(
                id: UUID(),
                threadID: threadID,
                senderID: peer,
                body: "Saturday?",
                createdAt: Date()
            )
        ]
        let store = LiveMessagingStore(currentUserID: me, remote: remote, cacheURL: cacheURL)
        store.refreshFromServer()
        try await waitUntil { store.unreadCount() == 2 }
        XCTAssertEqual(store.threads().first?.lastMessagePreview, "Saturday?")
        store.markThreadRead(threadID)
        XCTAssertEqual(store.unreadCount(), 0)
    }

    func testCacheSurvivesARelaunch() throws {
        let remote = FakeMessagingRemote(userID: me)
        let store = LiveMessagingStore(currentUserID: me, remote: remote, cacheURL: cacheURL)
        let thread = store.openOrCreateThread(
            for: MessageCollector(id: peer, displayName: "Bea", handle: "@bea"),
            watchContext: MessageWatchContext.from(sample: SampleWatchCatalog.rolexSubmariner)
        )
        _ = try store.sendMessage(threadID: thread.id, body: "Keep this", now: Date())

        let relaunched = LiveMessagingStore(currentUserID: me, remote: remote, cacheURL: cacheURL)
        XCTAssertEqual(relaunched.threads().first?.collector.handle, "@bea")
        XCTAssertEqual(relaunched.messages(in: thread.id).last?.body, "Keep this")
        XCTAssertEqual(relaunched.threads().first?.watchContext?.reference, "124060")
    }

    private func waitUntil(timeout: TimeInterval = 2, _ condition: @escaping () -> Bool) async throws {
        let start = Date()
        while Date().timeIntervalSince(start) < timeout {
            if condition() { return }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTFail("Timed out waiting for messaging state")
    }
}

private final class FakeMessagingRemote: MessagingRemote {
    let userID: UUID
    var inbox: [RemoteInboxThread] = []
    var messages: [UUID: [DirectMessage]] = [:]
    var sendError: Error?
    private var opened: [UUID: UUID] = [:]

    init(userID: UUID) {
        self.userID = userID
    }

    func currentUserID() async -> UUID? { userID }
    func accessToken() async -> String? { "token" }

    func openOrCreateThread(peerID: UUID, watchContext: MessageWatchContext?) async throws -> RemoteOpenedThread {
        let id = opened[peerID] ?? UUID()
        opened[peerID] = id
        return RemoteOpenedThread(
            id: id,
            watchContext: watchContext,
            lastMessagePreview: "",
            lastMessageAt: Date(),
            createdAt: Date(),
            updatedAt: Date(),
            participantLowID: min(userID, peerID),
            participantHighID: max(userID, peerID),
            participantLowUnreadCount: 0,
            participantHighUnreadCount: 0
        )
    }

    func inboxThreads() async throws -> [RemoteInboxThread] { inbox }

    func threadMessages(threadID: UUID) async throws -> [RemoteDirectMessage] {
        []
    }

    func sendMessage(threadID: UUID, body: String) async throws -> RemoteDirectMessage {
        if let sendError { throw sendError }
        let data = """
        {"id":"\(UUID().uuidString)","thread_id":"\(threadID.uuidString)","sender_id":"\(userID.uuidString)","body":"\(body)","created_at":"2026-12-31T12:00:00Z"}
        """.data(using: .utf8)!
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(RemoteDirectMessage.self, from: data)
    }

    func markThreadRead(threadID: UUID) async throws {}

    func toggleReaction(messageID: UUID, emoji: String) async throws -> [String: String] {
        [userID.uuidString: emoji]
    }
}

private extension RemoteInboxThread {
    static func fixture(id: UUID, peerID: UUID, unreadCount: Int, preview: String) -> RemoteInboxThread {
        let json = """
        {"id":"\(id.uuidString)","peer_id":"\(peerID.uuidString)","peer_display_name":"Bea","peer_handle":"@bea","watch_context":null,"unread_count":\(unreadCount),"last_message_preview":"\(preview)","last_message_at":"2026-12-31T12:00:00Z","created_at":"2026-12-31T11:00:00Z","updated_at":"2026-12-31T12:00:00Z"}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try! decoder.decode(RemoteInboxThread.self, from: Data(json.utf8))
    }
}

private func min(_ a: UUID, _ b: UUID) -> UUID {
    a.uuidString < b.uuidString ? a : b
}

private func max(_ a: UUID, _ b: UUID) -> UUID {
    a.uuidString < b.uuidString ? b : a
}
