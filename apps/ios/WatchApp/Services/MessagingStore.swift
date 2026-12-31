import Foundation

/// Thin messaging boundary. The mock store keeps threads in memory for the
/// session; a later Supabase Realtime client can adopt the same methods.
protocol MessagingServing: AnyObject {
    var currentUserID: UUID { get }
    var onChange: (() -> Void)? { get set }
    func threads() -> [MessageThread]
    func thread(id: UUID) -> MessageThread?
    func messages(in threadID: UUID) -> [DirectMessage]
    func unreadCount() -> Int
    func resolvedThreadID(_ id: UUID) -> UUID
    func setBlockedIDs(_ ids: Set<UUID>)
    @discardableResult
    func openOrCreateThread(for collector: MessageCollector, watchContext: MessageWatchContext?) -> MessageThread
    func markThreadRead(_ threadID: UUID)
    @discardableResult
    func sendMessage(threadID: UUID, body: String, now: Date) throws -> DirectMessage
    @discardableResult
    func toggleReaction(threadID: UUID, messageID: UUID, emoji: String, collectorID: UUID) throws -> DirectMessage
    func retryFailedSends()
    func start()
    func stop()
    func reset(currentUserID: UUID, now: Date)
}

extension MessagingServing {
    func resolvedThreadID(_ id: UUID) -> UUID { id }
    func setBlockedIDs(_ ids: Set<UUID>) {}
    func retryFailedSends() {}
    func start() {}
    func stop() {}
}

/// Session-scoped mock inbox. Seeded collector threads stay in memory so the
/// UI can ship before message tables and Realtime land.
final class MockMessagingStore: MessagingServing {
    private(set) var currentUserID: UUID
    var onChange: (() -> Void)?
    private var threadList: [MessageThread]
    private var messagesByThread: [UUID: [DirectMessage]]
    private var blockedIDs: Set<UUID> = []
    private let failsSends: Bool

    init(currentUserID: UUID, now: Date = Date(), failsSends: Bool = false) {
        self.currentUserID = currentUserID
        self.failsSends = failsSends
        let seeded = MessageSeed.inbox(currentUserID: currentUserID, now: now)
        self.threadList = seeded.threads
        self.messagesByThread = seeded.messagesByThread
    }

    func threads() -> [MessageThread] {
        threadList
            .filter { !blockedIDs.contains($0.collector.id) }
            .sorted { $0.lastMessageAt > $1.lastMessageAt }
    }

    func setBlockedIDs(_ ids: Set<UUID>) {
        blockedIDs = ids
    }

    func thread(id: UUID) -> MessageThread? {
        threadList.first { $0.id == id }
    }

    func messages(in threadID: UUID) -> [DirectMessage] {
        (messagesByThread[threadID] ?? []).sorted { $0.createdAt < $1.createdAt }
    }

    func unreadCount() -> Int {
        threadList.reduce(0) { $0 + max(0, $1.unreadCount) }
    }

    @discardableResult
    func openOrCreateThread(for collector: MessageCollector, watchContext: MessageWatchContext?) -> MessageThread {
        if let index = threadList.firstIndex(where: { $0.collector.id == collector.id }) {
            threadList[index].collector = collector
            threadList[index].updatedAt = Date()
            return threadList[index]
        }

        let now = Date()
        let thread = MessageThread(
            id: UUID(),
            collector: collector,
            watchContext: watchContext,
            unreadCount: 0,
            lastMessagePreview: "",
            lastMessageAt: now,
            createdAt: now,
            updatedAt: now
        )
        threadList.insert(thread, at: 0)
        messagesByThread[thread.id] = []
        return thread
    }

    func markThreadRead(_ threadID: UUID) {
        guard let index = threadList.firstIndex(where: { $0.id == threadID }) else { return }
        threadList[index].unreadCount = 0
    }

    @discardableResult
    func sendMessage(threadID: UUID, body: String, now: Date = Date()) throws -> DirectMessage {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw MessagingError.emptyMessage }
        guard let index = threadList.firstIndex(where: { $0.id == threadID }) else {
            throw MessagingError.threadNotFound
        }

        let message = DirectMessage(
            id: UUID(),
            threadID: threadID,
            senderID: currentUserID,
            body: trimmed,
            createdAt: now,
            delivery: failsSends ? .failed : .sent
        )
        var messages = messagesByThread[threadID] ?? []
        messages.append(message)
        messagesByThread[threadID] = messages

        threadList[index].lastMessagePreview = trimmed
        threadList[index].lastMessageAt = now
        threadList[index].updatedAt = now
        threadList[index].unreadCount = 0
        onChange?()
        return message
    }

    @discardableResult
    func toggleReaction(threadID: UUID, messageID: UUID, emoji: String, collectorID: UUID) throws -> DirectMessage {
        guard threadList.contains(where: { $0.id == threadID }) else {
            throw MessagingError.threadNotFound
        }
        var messages = messagesByThread[threadID] ?? []
        guard let index = messages.firstIndex(where: { $0.id == messageID }) else {
            throw MessagingError.messageNotFound
        }
        let key = collectorID.uuidString
        if messages[index].reactions[key] == emoji {
            messages[index].reactions.removeValue(forKey: key)
        } else {
            messages[index].reactions[key] = emoji
        }
        messagesByThread[threadID] = messages
        return messages[index]
    }

    func retryFailedSends() {
        for threadID in messagesByThread.keys {
            messagesByThread[threadID] = messagesByThread[threadID]?.map { message in
                var copy = message
                if copy.delivery == .failed {
                    copy.delivery = .sent
                }
                return copy
            }
        }
        onChange?()
    }

    func reset(currentUserID: UUID, now: Date = Date()) {
        self.currentUserID = currentUserID
        let seeded = MessageSeed.inbox(currentUserID: currentUserID, now: now)
        threadList = seeded.threads
        messagesByThread = seeded.messagesByThread
    }
}
