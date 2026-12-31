import Foundation

struct RemoteInboxThread: Decodable, Equatable {
    var id: UUID
    var peerID: UUID
    var peerDisplayName: String
    var peerHandle: String?
    var watchContext: MessageWatchContext?
    var unreadCount: Int
    var lastMessagePreview: String
    var lastMessageAt: Date
    var createdAt: Date
    var updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case peerID = "peer_id"
        case peerDisplayName = "peer_display_name"
        case peerHandle = "peer_handle"
        case watchContext = "watch_context"
        case unreadCount = "unread_count"
        case lastMessagePreview = "last_message_preview"
        case lastMessageAt = "last_message_at"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        peerID = try container.decode(UUID.self, forKey: .peerID)
        peerDisplayName = try container.decode(String.self, forKey: .peerDisplayName)
        peerHandle = try container.decodeIfPresent(String.self, forKey: .peerHandle)
        watchContext = try? container.decodeIfPresent(MessageWatchContext.self, forKey: .watchContext)
        unreadCount = try container.decode(Int.self, forKey: .unreadCount)
        lastMessagePreview = try container.decode(String.self, forKey: .lastMessagePreview)
        lastMessageAt = try container.decode(Date.self, forKey: .lastMessageAt)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }

    func asThread() -> MessageThread {
        MessageThread(
            id: id,
            collector: MessageCollector(
                id: peerID,
                displayName: peerDisplayName,
                handle: peerHandle ?? ""
            ),
            watchContext: watchContext,
            unreadCount: unreadCount,
            lastMessagePreview: lastMessagePreview,
            lastMessageAt: lastMessageAt,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

struct RemoteDirectMessage: Decodable, Equatable {
    var id: UUID
    var threadID: UUID
    var senderID: UUID
    var body: String
    var createdAt: Date
    var reactions: [String: String]

    enum CodingKeys: String, CodingKey {
        case id
        case threadID = "thread_id"
        case senderID = "sender_id"
        case body
        case createdAt = "created_at"
        case reactions
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        threadID = try container.decode(UUID.self, forKey: .threadID)
        senderID = try container.decode(UUID.self, forKey: .senderID)
        body = try container.decode(String.self, forKey: .body)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        if let map = try? container.decode([String: String].self, forKey: .reactions) {
            reactions = map
        } else {
            reactions = [:]
        }
    }

    func asMessage() -> DirectMessage {
        DirectMessage(
            id: id,
            threadID: threadID,
            senderID: senderID,
            body: body,
            createdAt: createdAt,
            reactions: reactions
        )
    }
}

struct RemoteOpenedThread: Decodable {
    var id: UUID
    var watchContext: MessageWatchContext?
    var lastMessagePreview: String
    var lastMessageAt: Date
    var createdAt: Date
    var updatedAt: Date
    var participantLowID: UUID
    var participantHighID: UUID
    var participantLowUnreadCount: Int
    var participantHighUnreadCount: Int

    enum CodingKeys: String, CodingKey {
        case id
        case watchContext = "watch_context"
        case lastMessagePreview = "last_message_preview"
        case lastMessageAt = "last_message_at"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case participantLowID = "participant_low_id"
        case participantHighID = "participant_high_id"
        case participantLowUnreadCount = "participant_low_unread_count"
        case participantHighUnreadCount = "participant_high_unread_count"
    }
}

protocol MessagingRemote: AnyObject {
    func currentUserID() async -> UUID?
    func accessToken() async -> String?
    func openOrCreateThread(peerID: UUID, watchContext: MessageWatchContext?) async throws -> RemoteOpenedThread
    func inboxThreads() async throws -> [RemoteInboxThread]
    func threadMessages(threadID: UUID) async throws -> [RemoteDirectMessage]
    func sendMessage(threadID: UUID, body: String) async throws -> RemoteDirectMessage
    func markThreadRead(threadID: UUID) async throws
    func toggleReaction(messageID: UUID, emoji: String) async throws -> [String: String]
}

extension SupabaseHTTPClient: MessagingRemote {
    func currentUserID() async -> UUID? {
        await currentSession()?.userID
    }

    func accessToken() async -> String? {
        await currentSession()?.accessToken
    }

    func openOrCreateThread(peerID: UUID, watchContext: MessageWatchContext?) async throws -> RemoteOpenedThread {
        struct Params: Encodable {
            let p_other_user_id: String
            let p_watch_context: MessageWatchContext?
        }
        return try await rpc(
            "open_or_create_thread",
            params: Params(
                p_other_user_id: peerID.uuidString.lowercased(),
                p_watch_context: watchContext
            )
        )
    }

    func inboxThreads() async throws -> [RemoteInboxThread] {
        struct Params: Encodable { let p_limit: Int }
        return try await rpc("get_inbox_threads", params: Params(p_limit: 100))
    }

    func threadMessages(threadID: UUID) async throws -> [RemoteDirectMessage] {
        struct Params: Encodable {
            let p_thread_id: String
            let p_limit: Int
        }
        let rows: [RemoteDirectMessage] = try await rpc(
            "get_thread_messages",
            params: Params(p_thread_id: threadID.uuidString.lowercased(), p_limit: 200)
        )
        return rows.reversed()
    }

    func sendMessage(threadID: UUID, body: String) async throws -> RemoteDirectMessage {
        struct Params: Encodable {
            let p_thread_id: String
            let p_body: String
        }
        return try await rpc(
            "send_direct_message",
            params: Params(p_thread_id: threadID.uuidString.lowercased(), p_body: body)
        )
    }

    func markThreadRead(threadID: UUID) async throws {
        struct Params: Encodable { let p_thread_id: String }
        _ = try await sendRaw(
            path: "/rest/v1/rpc/mark_thread_read",
            method: "POST",
            body: try JSONEncoder().encode(Params(p_thread_id: threadID.uuidString.lowercased())),
            requiresAuth: true,
            allowRefreshRetry: true
        )
    }

    func toggleReaction(messageID: UUID, emoji: String) async throws -> [String: String] {
        struct Params: Encodable {
            let p_message_id: String
            let p_emoji: String
        }
        return try await rpc(
            "toggle_message_reaction",
            params: Params(p_message_id: messageID.uuidString.lowercased(), p_emoji: emoji)
        )
    }
}
