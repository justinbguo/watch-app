import Foundation

/// On-device inbox cache that persists threads and retries failed sends.
struct MessagingCacheState: Codable, Equatable {
    var currentUserID: UUID
    var threads: [MessageThread]
    var messagesByThread: [UUID: [DirectMessage]]
    var threadRemap: [UUID: UUID]
    var pendingOpens: [PendingThreadOpen]
    var blockedIDs: [UUID]

    static func empty(userID: UUID) -> MessagingCacheState {
        MessagingCacheState(
            currentUserID: userID,
            threads: [],
            messagesByThread: [:],
            threadRemap: [:],
            pendingOpens: [],
            blockedIDs: []
        )
    }
}

struct PendingThreadOpen: Codable, Equatable {
    var localThreadID: UUID
    var collector: MessageCollector
    var watchContext: MessageWatchContext?
}

/// Live `MessagingServing` backed by Postgres RPCs and Realtime.
/// UITestMode and unconfigured builds keep `MockMessagingStore`.
final class LiveMessagingStore: MessagingServing {
    private(set) var currentUserID: UUID
    var onChange: (() -> Void)?

    private let remote: MessagingRemote
    private let cacheURL: URL
    private let realtime: MessagingRealtimeClient?
    private var state: MessagingCacheState
    private var blockedIDs: Set<UUID> = []
    private var refreshTask: Task<Void, Never>?
    private var retryTask: Task<Void, Never>?
    private let lock = NSLock()

    init(
        currentUserID: UUID,
        remote: MessagingRemote,
        cacheURL: URL = LiveMessagingStore.defaultCacheURL(),
        realtime: MessagingRealtimeClient? = nil
    ) {
        self.currentUserID = currentUserID
        self.remote = remote
        self.cacheURL = cacheURL
        self.realtime = realtime
        self.state = Self.load(from: cacheURL, userID: currentUserID)
        self.blockedIDs = Set(state.blockedIDs)
        realtime?.onChange = { [weak self] in
            self?.refreshFromServer()
        }
    }

    static func defaultCacheURL() -> URL {
        LocalWatchAppService.defaultDirectory().appendingPathComponent("messages.json")
    }

    func start() {
        refreshFromServer()
        retryFailedSends()
        Task { [weak self] in
            guard let self, let token = await self.remote.accessToken() else { return }
            await MainActor.run { self.realtime?.start(accessToken: token) }
        }
    }

    func stop() {
        refreshTask?.cancel()
        retryTask?.cancel()
        realtime?.stop()
    }

    func threads() -> [MessageThread] {
        lock.lock(); defer { lock.unlock() }
        return state.threads
            .filter { !blockedIDs.contains($0.collector.id) }
            .sorted { $0.lastMessageAt > $1.lastMessageAt }
    }

    func thread(id: UUID) -> MessageThread? {
        let resolved = resolvedThreadID(id)
        return threads().first { $0.id == resolved }
    }

    func messages(in threadID: UUID) -> [DirectMessage] {
        let resolved = resolvedThreadID(threadID)
        lock.lock(); defer { lock.unlock() }
        return (state.messagesByThread[resolved] ?? []).sorted { $0.createdAt < $1.createdAt }
    }

    func unreadCount() -> Int {
        threads().reduce(0) { $0 + max(0, $1.unreadCount) }
    }

    func resolvedThreadID(_ id: UUID) -> UUID {
        lock.lock(); defer { lock.unlock() }
        return state.threadRemap[id] ?? id
    }

    func setBlockedIDs(_ ids: Set<UUID>) {
        lock.lock()
        blockedIDs = ids
        state.blockedIDs = Array(ids)
        persistLocked()
        lock.unlock()
        notify()
    }

    @discardableResult
    func openOrCreateThread(for collector: MessageCollector, watchContext: MessageWatchContext?) -> MessageThread {
        if blockedIDs.contains(collector.id) {
            return MessageThread(
                id: UUID(),
                collector: collector,
                watchContext: watchContext,
                unreadCount: 0,
                lastMessagePreview: "",
                lastMessageAt: Date(),
                createdAt: Date(),
                updatedAt: Date()
            )
        }
        lock.lock()
        if let existing = state.threads.first(where: { $0.collector.id == collector.id }) {
            lock.unlock()
            Task { await self.syncOpen(collector: collector, watchContext: watchContext, localID: existing.id) }
            return existing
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
        state.threads.insert(thread, at: 0)
        state.messagesByThread[thread.id] = []
        state.pendingOpens.append(
            PendingThreadOpen(localThreadID: thread.id, collector: collector, watchContext: watchContext)
        )
        persistLocked()
        lock.unlock()
        notify()
        Task { await self.syncOpen(collector: collector, watchContext: watchContext, localID: thread.id) }
        return thread
    }

    func markThreadRead(_ threadID: UUID) {
        let resolved = resolvedThreadID(threadID)
        lock.lock()
        if let index = state.threads.firstIndex(where: { $0.id == resolved }) {
            state.threads[index].unreadCount = 0
        }
        persistLocked()
        lock.unlock()
        notify()
        Task {
            try? await remote.markThreadRead(threadID: resolved)
        }
    }

    @discardableResult
    func sendMessage(threadID: UUID, body: String, now: Date) throws -> DirectMessage {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw MessagingError.emptyMessage }
        let resolved = resolvedThreadID(threadID)
        lock.lock()
        guard let index = state.threads.firstIndex(where: { $0.id == resolved }) else {
            lock.unlock()
            throw MessagingError.threadNotFound
        }
        if blockedIDs.contains(state.threads[index].collector.id) {
            lock.unlock()
            throw MessagingError.blocked
        }
        let message = DirectMessage(
            id: UUID(),
            threadID: resolved,
            senderID: currentUserID,
            body: trimmed,
            createdAt: now,
            delivery: .pending
        )
        var lines = state.messagesByThread[resolved] ?? []
        lines.append(message)
        state.messagesByThread[resolved] = lines
        state.threads[index].lastMessagePreview = trimmed
        state.threads[index].lastMessageAt = now
        state.threads[index].updatedAt = now
        state.threads[index].unreadCount = 0
        persistLocked()
        lock.unlock()
        notify()
        Task { await self.flushSend(message) }
        return message
    }

    @discardableResult
    func toggleReaction(threadID: UUID, messageID: UUID, emoji: String, collectorID: UUID) throws -> DirectMessage {
        let resolved = resolvedThreadID(threadID)
        lock.lock()
        guard var lines = state.messagesByThread[resolved],
              let index = lines.firstIndex(where: { $0.id == messageID }) else {
            lock.unlock()
            throw MessagingError.messageNotFound
        }
        let key = collectorID.uuidString
        if lines[index].reactions[key] == emoji {
            lines[index].reactions.removeValue(forKey: key)
        } else {
            lines[index].reactions[key] = emoji
        }
        state.messagesByThread[resolved] = lines
        persistLocked()
        let updated = lines[index]
        lock.unlock()
        notify()
        Task {
            if let reactions = try? await remote.toggleReaction(messageID: messageID, emoji: emoji) {
                self.replaceReactions(threadID: resolved, messageID: messageID, reactions: reactions)
            }
        }
        return updated
    }

    func retryFailedSends() {
        lock.lock()
        let failed = state.messagesByThread.values.flatMap { $0 }.filter { $0.delivery == .failed || $0.delivery == .pending }
        for threadID in state.messagesByThread.keys {
            state.messagesByThread[threadID] = state.messagesByThread[threadID]?.map { message in
                var copy = message
                if copy.delivery == .failed { copy.delivery = .pending }
                return copy
            }
        }
        persistLocked()
        lock.unlock()
        notify()
        for open in pendingOpens() {
            Task { await self.syncOpen(collector: open.collector, watchContext: open.watchContext, localID: open.localThreadID) }
        }
        for message in failed {
            Task { await self.flushSend(message) }
        }
    }

    func reset(currentUserID: UUID, now: Date) {
        stop()
        lock.lock()
        self.currentUserID = currentUserID
        state = .empty(userID: currentUserID)
        persistLocked()
        lock.unlock()
        notify()
        start()
    }

    func refreshFromServer() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            await self?.pullInbox()
        }
    }

    private func pendingOpens() -> [PendingThreadOpen] {
        lock.lock(); defer { lock.unlock() }
        return state.pendingOpens
    }

    private func pullInbox() async {
        do {
            if let remoteID = await remote.currentUserID() {
                currentUserID = remoteID
            }
            let inbox = try await remote.inboxThreads()
            var nextMessages: [UUID: [DirectMessage]] = [:]
            for thread in inbox {
                let rows = (try? await remote.threadMessages(threadID: thread.id)) ?? []
                nextMessages[thread.id] = rows.map { $0.asMessage() }
            }
            lock.lock()
            let pending = state.messagesByThread.values.flatMap { $0 }.filter { $0.delivery != .sent }
            var mergedThreads = inbox.map { $0.asThread() }
            for local in state.threads where !mergedThreads.contains(where: { $0.collector.id == local.collector.id }) {
                mergedThreads.append(local)
            }
            var mergedMessages = nextMessages
            for message in pending {
                let threadID = state.threadRemap[message.threadID] ?? message.threadID
                var lines = mergedMessages[threadID] ?? []
                if !lines.contains(where: { $0.id == message.id || ($0.body == message.body && $0.senderID == message.senderID && abs($0.createdAt.timeIntervalSince(message.createdAt)) < 2) }) {
                    var copy = message
                    copy.threadID = threadID
                    lines.append(copy)
                }
                mergedMessages[threadID] = lines
            }
            state.threads = mergedThreads
            state.messagesByThread = mergedMessages
            persistLocked()
            lock.unlock()
            notify()
        } catch {
            // Keep the last cached inbox while the phone is offline.
        }
    }

    private func syncOpen(collector: MessageCollector, watchContext: MessageWatchContext?, localID: UUID) async {
        do {
            let opened = try await remote.openOrCreateThread(peerID: collector.id, watchContext: watchContext)
            lock.lock()
            state.threadRemap[localID] = opened.id
            if let index = state.threads.firstIndex(where: { $0.id == localID || $0.id == opened.id }) {
                var thread = state.threads[index]
                let oldID = thread.id
                thread.id = opened.id
                thread.watchContext = watchContext ?? thread.watchContext
                thread.updatedAt = opened.updatedAt
                state.threads[index] = thread
                if oldID != opened.id {
                    state.messagesByThread[opened.id] = (state.messagesByThread[oldID] ?? []).map { message in
                        var copy = message
                        copy.threadID = opened.id
                        return copy
                    }
                    state.messagesByThread[oldID] = nil
                }
            }
            state.pendingOpens.removeAll { $0.localThreadID == localID }
            persistLocked()
            lock.unlock()
            notify()
            await pullInbox()
        } catch {
            // Leave the local thread in place and retry on the next start.
        }
    }

    private func flushSend(_ message: DirectMessage) async {
        let threadID = resolvedThreadID(message.threadID)
        do {
            if pendingOpens().contains(where: { $0.localThreadID == message.threadID || $0.localThreadID == threadID }) {
                if let thread = thread(id: threadID) {
                    await syncOpen(collector: thread.collector, watchContext: thread.watchContext, localID: message.threadID)
                }
            }
            let sent = try await remote.sendMessage(threadID: resolvedThreadID(threadID), body: message.body)
            lock.lock()
            let resolved = state.threadRemap[message.threadID] ?? message.threadID
            var lines = state.messagesByThread[resolved] ?? []
            if let index = lines.firstIndex(where: { $0.id == message.id }) {
                lines[index] = sent.asMessage()
            } else if !lines.contains(where: { $0.id == sent.id }) {
                lines.append(sent.asMessage())
            }
            state.messagesByThread[resolved] = lines
            persistLocked()
            lock.unlock()
            notify()
        } catch {
            lock.lock()
            let resolved = state.threadRemap[message.threadID] ?? message.threadID
            if var lines = state.messagesByThread[resolved],
               let index = lines.firstIndex(where: { $0.id == message.id }) {
                lines[index].delivery = .failed
                state.messagesByThread[resolved] = lines
            }
            persistLocked()
            lock.unlock()
            notify()
        }
    }

    private func replaceReactions(threadID: UUID, messageID: UUID, reactions: [String: String]) {
        lock.lock()
        if var lines = state.messagesByThread[threadID],
           let index = lines.firstIndex(where: { $0.id == messageID }) {
            lines[index].reactions = reactions
            state.messagesByThread[threadID] = lines
            persistLocked()
        }
        lock.unlock()
        notify()
    }

    private func persistLocked() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(state) else { return }
        try? FileManager.default.createDirectory(at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: cacheURL, options: .atomic)
    }

    private func notify() {
        DispatchQueue.main.async { [weak self] in
            self?.onChange?()
        }
    }

    private static func load(from url: URL, userID: UUID) -> MessagingCacheState {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: url),
              let state = try? decoder.decode(MessagingCacheState.self, from: data),
              state.currentUserID == userID else {
            return .empty(userID: userID)
        }
        return state
    }
}
