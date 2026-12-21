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
        XCTAssertEqual(store.thread(id: MessageSeed.mayaThreadID)?.watchContext?.reference, "124060")
        XCTAssertEqual(store.thread(id: MessageSeed.julianThreadID)?.watchContext?.displayTitle, "Omega Speedmaster Professional")
    }

    func testOpeningAThreadMarksItReadAndClearsUnread() {
        store.markThreadRead(MessageSeed.mayaThreadID)
        XCTAssertEqual(store.thread(id: MessageSeed.mayaThreadID)?.unreadCount, 0)
        XCTAssertEqual(store.unreadCount(), 1)

        store.markThreadRead(MessageSeed.elenaThreadID)
        XCTAssertEqual(store.unreadCount(), 0)
    }

    func testOpenOrCreateThreadReusesCollectorAndUpdatesWatchContext() {
        let maya = MessageCollector(id: FeedSeed.mayaID, displayName: "Maya Chen", handle: "@maya.wrist")
        let original = store.openOrCreateThread(for: maya, watchContext: nil)
        XCTAssertEqual(original.id, MessageSeed.mayaThreadID)
        XCTAssertEqual(store.threads().count, 4)

        let santos = MessageWatchContext.from(sample: SampleWatchCatalog.cartierSantos)
        let updated = store.openOrCreateThread(for: maya, watchContext: santos)
        XCTAssertEqual(updated.id, MessageSeed.mayaThreadID)
        XCTAssertEqual(updated.watchContext?.reference, SampleWatchCatalog.cartierSantos.referenceNumber)
        XCTAssertEqual(store.threads().count, 4)
    }

    func testOpenOrCreateThreadCreatesANewConversation() {
        let collector = MessageCollector(
            id: UUID(uuidString: "00000000-0000-0000-0000-00000000f099")!,
            displayName: "Priya Shah",
            handle: "@priya.dials"
        )
        let context = MessageWatchContext.from(sample: SampleWatchCatalog.rolexSubmariner)
        let created = store.openOrCreateThread(for: collector, watchContext: context)

        XCTAssertEqual(store.threads().count, 5)
        XCTAssertEqual(created.collector.handle, "@priya.dials")
        XCTAssertEqual(created.watchContext?.reference, "124060")
        XCTAssertEqual(created.unreadCount, 0)
        XCTAssertTrue(store.messages(in: created.id).isEmpty)

        let again = store.openOrCreateThread(for: collector, watchContext: context)
        XCTAssertEqual(again.id, created.id)
        XCTAssertEqual(store.threads().count, 5)
    }

    func testSendingAMessageAppendsPreviewAndClearsUnread() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_100)
        let sent = try store.sendMessage(
            threadID: MessageSeed.elenaThreadID,
            body: "  It wears closer to a 37.  ",
            now: now
        )

        XCTAssertEqual(sent.body, "It wears closer to a 37.")
        XCTAssertEqual(sent.senderID, currentUserID)
        XCTAssertEqual(store.messages(in: MessageSeed.elenaThreadID).last?.body, "It wears closer to a 37.")
        XCTAssertEqual(store.thread(id: MessageSeed.elenaThreadID)?.lastMessagePreview, "It wears closer to a 37.")
        XCTAssertEqual(store.thread(id: MessageSeed.elenaThreadID)?.unreadCount, 0)
        XCTAssertEqual(store.unreadCount(), 1)
        XCTAssertEqual(store.threads().first?.id, MessageSeed.elenaThreadID)
    }

    func testSendingRejectsEmptyBodyAndUnknownThread() {
        XCTAssertThrowsError(try store.sendMessage(threadID: MessageSeed.mayaThreadID, body: "   ")) { error in
            XCTAssertEqual(error as? MessagingError, .emptyMessage)
        }
        XCTAssertThrowsError(try store.sendMessage(threadID: UUID(), body: "Hello")) { error in
            XCTAssertEqual(error as? MessagingError, .threadNotFound)
        }
    }

    func testWatchContextBuildsFromAFeedPost() {
        let post = FeedSeed.posts(now: Date(timeIntervalSince1970: 1_800_000_000))[0]
        let context = MessageWatchContext.from(post: post)
        XCTAssertEqual(context.displayTitle, "Rolex Submariner")
        XCTAssertEqual(context.reference, "124060")
        XCTAssertEqual(context.artworkStyle, .submariner)
        XCTAssertEqual(context.feedPostID, FeedSeed.mayaPostID)
        XCTAssertGreaterThan(context.marketValueCents, 0)
    }

    func testMessagingModelsRoundTripThroughCodable() throws {
        let thread = try XCTUnwrap(store.thread(id: MessageSeed.mayaThreadID))
        let message = try XCTUnwrap(store.messages(in: thread.id).first)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let decodedThread = try decoder.decode(MessageThread.self, from: encoder.encode(thread))
        let decodedMessage = try decoder.decode(DirectMessage.self, from: encoder.encode(message))
        XCTAssertEqual(decodedThread, thread)
        XCTAssertEqual(decodedMessage, message)
        XCTAssertEqual(decodedThread.watchContext?.reference, "124060")
    }
}
