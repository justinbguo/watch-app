import XCTest
@testable import WatchApp

final class MessagingStoreTests: XCTestCase {
    private let currentUserID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    private var store: MockMessagingStore!

    override func setUp() {
        super.setUp()
        store = MockMessagingStore(currentUserID: currentUserID, now: Date(timeIntervalSince1970: 1_800_000_000))
    }

    func testSeededInboxTracksUnreadCounts() {
        XCTAssertEqual(store.threads().count, 4)
        XCTAssertEqual(store.unreadCount(), 2)
        XCTAssertEqual(store.thread(id: MessageSeed.mayaThreadID)?.unreadCount, 1)
        XCTAssertEqual(store.thread(id: MessageSeed.elenaThreadID)?.unreadCount, 1)
        XCTAssertEqual(store.thread(id: MessageSeed.julianThreadID)?.unreadCount, 0)
        XCTAssertEqual(store.thread(id: MessageSeed.noahThreadID)?.unreadCount, 0)
        XCTAssertNil(store.thread(id: MessageSeed.mayaThreadID)?.watchContext)
        XCTAssertEqual(store.thread(id: MessageSeed.julianThreadID)?.watchContext?.reference, "310.30.42.50.01.001")
        XCTAssertEqual(store.thread(id: MessageSeed.mayaThreadID)?.collector.resolvedDisplayName, "Maya Chen")
    }

    func testOpeningAThreadMarksItReadAndClearsUnread() {
        store.markThreadRead(MessageSeed.mayaThreadID)
        XCTAssertEqual(store.thread(id: MessageSeed.mayaThreadID)?.unreadCount, 0)
        XCTAssertEqual(store.unreadCount(), 1)

        store.markThreadRead(MessageSeed.elenaThreadID)
        XCTAssertEqual(store.unreadCount(), 0)
    }

    func testOpenOrCreateThreadReusesCollectorWithoutWatchContext() {
        let maya = MessageCollector(id: FeedSeed.mayaID, displayName: "Maya Chen", handle: "@maya.wrist")
        let original = store.openOrCreateThread(for: maya, watchContext: nil)
        XCTAssertEqual(original.id, MessageSeed.mayaThreadID)
        XCTAssertEqual(store.threads().count, 4)
        XCTAssertNil(original.watchContext)

        let santos = MessageWatchContext.from(sample: SampleWatchCatalog.cartierSantos)
        let updated = store.openOrCreateThread(for: maya, watchContext: santos)
        XCTAssertEqual(updated.id, MessageSeed.mayaThreadID)
        XCTAssertNil(updated.watchContext)
        XCTAssertEqual(store.threads().count, 4)
    }

    func testOpenOrCreateThreadCreatesANewConversation() {
        let collector = MessageCollector(
            id: UUID(uuidString: "00000000-0000-0000-0000-00000000f099")!,
            displayName: "Priya Shah",
            handle: "@priya.dials"
        )
        let created = store.openOrCreateThread(for: collector, watchContext: nil)

        XCTAssertEqual(store.threads().count, 5)
        XCTAssertEqual(created.collector.handle, "@priya.dials")
        XCTAssertNil(created.watchContext)
        XCTAssertEqual(created.unreadCount, 0)
        XCTAssertTrue(store.messages(in: created.id).isEmpty)

        let again = store.openOrCreateThread(for: collector, watchContext: nil)
        XCTAssertEqual(again.id, created.id)
        XCTAssertEqual(store.threads().count, 5)
    }

    func testSendingAMessageAppendsPreviewAndClearsUnread() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_100)
        let sent = try store.sendMessage(
            threadID: MessageSeed.elenaThreadID,
            body: "  Coffee sounds good.  ",
            now: now
        )

        XCTAssertEqual(sent.body, "Coffee sounds good.")
        XCTAssertEqual(sent.senderID, currentUserID)
        XCTAssertEqual(store.messages(in: MessageSeed.elenaThreadID).last?.body, "Coffee sounds good.")
        XCTAssertEqual(store.thread(id: MessageSeed.elenaThreadID)?.lastMessagePreview, "Coffee sounds good.")
        XCTAssertEqual(store.thread(id: MessageSeed.elenaThreadID)?.unreadCount, 0)
        XCTAssertEqual(store.unreadCount(), 1)
        XCTAssertEqual(store.threads().first?.id, MessageSeed.elenaThreadID)
    }

    func testFailedMockSendStaysOnTheThreadUntilRetry() throws {
        let failing = MockMessagingStore(
            currentUserID: currentUserID,
            now: Date(timeIntervalSince1970: 1_800_000_000),
            failsSends: true
        )
        let sent = try failing.sendMessage(
            threadID: MessageSeed.mayaThreadID,
            body: "Still here",
            now: Date(timeIntervalSince1970: 1_800_000_100)
        )
        XCTAssertEqual(sent.delivery, .failed)
        XCTAssertEqual(failing.messages(in: MessageSeed.mayaThreadID).last?.delivery, .failed)

        failing.retryFailedSends()
        XCTAssertEqual(failing.messages(in: MessageSeed.mayaThreadID).last?.delivery, .sent)
        XCTAssertEqual(failing.messages(in: MessageSeed.mayaThreadID).last?.body, "Still here")
    }

    func testSendingRejectsEmptyBodyAndUnknownThread() {
        XCTAssertThrowsError(try store.sendMessage(threadID: MessageSeed.mayaThreadID, body: "   ")) { error in
            XCTAssertEqual(error as? MessagingError, .emptyMessage)
        }
        XCTAssertThrowsError(try store.sendMessage(threadID: UUID(), body: "Hello")) { error in
            XCTAssertEqual(error as? MessagingError, .threadNotFound)
        }
    }

    func testToggleReactionAddsAndRemovesCollectorEmoji() throws {
        let message = try XCTUnwrap(store.messages(in: MessageSeed.mayaThreadID).last)
        let reacted = try store.toggleReaction(
            threadID: MessageSeed.mayaThreadID,
            messageID: message.id,
            emoji: "🔥",
            collectorID: currentUserID
        )
        XCTAssertEqual(reacted.reactions[currentUserID.uuidString], "🔥")

        let cleared = try store.toggleReaction(
            threadID: MessageSeed.mayaThreadID,
            messageID: message.id,
            emoji: "🔥",
            collectorID: currentUserID
        )
        XCTAssertNil(cleared.reactions[currentUserID.uuidString])
    }

    func testWatchContextStillBuildsFromAFeedPostForLegacyPayloads() {
        let post = FeedSeed.posts(now: Date(timeIntervalSince1970: 1_800_000_000))[0]
        let context = MessageWatchContext.from(post: post)
        XCTAssertEqual(context.displayTitle, "Rolex Submariner")
        XCTAssertEqual(context.reference, "124060")
        XCTAssertEqual(context.artworkStyle, .submariner)
        XCTAssertEqual(context.feedPostID, FeedSeed.mayaPostID)
        XCTAssertGreaterThan(context.marketValueCents, 0)
    }

    func testMessagingModelsRoundTripThroughCodableAndDecodeLegacyWatchContext() throws {
        var thread = try XCTUnwrap(store.thread(id: MessageSeed.mayaThreadID))
        thread.watchContext = MessageWatchContext.from(sample: SampleWatchCatalog.rolexSubmariner)
        let message = try XCTUnwrap(store.messages(in: thread.id).first)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let decodedThread = try decoder.decode(MessageThread.self, from: encoder.encode(thread))
        let decodedMessage = try decoder.decode(DirectMessage.self, from: encoder.encode(message))
        XCTAssertEqual(decodedThread.watchContext?.reference, "124060")
        XCTAssertEqual(decodedMessage.body, message.body)
        XCTAssertEqual(decodedMessage.reactions, [:])

        let legacy = """
        {"id":"00000000-0000-0000-0000-00000000e001","thread_id":"00000000-0000-0000-0000-00000000c001","sender_id":"00000000-0000-0000-0000-000000000001","body":"Hello","created_at":"2026-01-15T12:00:00Z"}
        """.data(using: .utf8)!
        let legacyMessage = try decoder.decode(DirectMessage.self, from: legacy)
        XCTAssertEqual(legacyMessage.body, "Hello")
        XCTAssertTrue(legacyMessage.reactions.isEmpty)
    }
}
