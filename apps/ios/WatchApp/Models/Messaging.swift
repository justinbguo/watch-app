import Foundation

/// Collector identity used to open or resume a 1:1 thread.
struct MessageCollector: Identifiable, Codable, Hashable {
    var id: UUID
    var displayName: String
    var handle: String

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case handle
    }

    var resolvedDisplayName: String {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Collector" : trimmed
    }

    var resolvedHandle: String {
        Profile.normalizedHandle(handle)
    }

    var avatarLetter: String {
        String(resolvedDisplayName.prefix(1))
    }

    init(id: UUID, displayName: String, handle: String) {
        self.id = id
        self.displayName = displayName
        self.handle = handle
    }

    init(post: FeedPost) {
        self.init(
            id: post.authorID,
            displayName: post.resolvedAuthorName,
            handle: post.resolvedHandle
        )
    }
}

/// Compact watch attached to a thread when a collector messages from a Feed post.
struct MessageWatchContext: Codable, Hashable {
    var brand: String
    var model: String
    var reference: String
    var artworkStyle: WatchArtworkStyle
    var marketValueCents: Int
    var feedPostID: UUID?

    enum CodingKeys: String, CodingKey {
        case brand
        case model
        case reference
        case artworkStyle = "artwork_style"
        case marketValueCents = "market_value_cents"
        case feedPostID = "feed_post_id"
    }

    var displayTitle: String {
        WatchNameFormatting.displayTitle(brand: brand, model: model)
    }

    var pillTitle: String {
        displayTitle
    }

    static func from(post: FeedPost) -> MessageWatchContext {
        let match = WatchArtworkAsset.catalogMatch(
            watchName: post.resolvedWatchName
        )
        if let match {
            return MessageWatchContext(
                brand: match.brand,
                model: match.model,
                reference: match.referenceNumber,
                artworkStyle: match.artworkStyle,
                marketValueCents: match.estimatedMarketValueCents,
                feedPostID: post.id
            )
        }

        let title = post.resolvedWatchName
        return MessageWatchContext(
            brand: WatchNameFormatting.displayBrand(brand: nil, model: title),
            model: WatchNameFormatting.displayModel(brand: nil, model: title),
            reference: "",
            artworkStyle: post.artworkStyle ?? .generic,
            marketValueCents: 0,
            feedPostID: post.id
        )
    }

    static func from(sample: SampleWatchReference, feedPostID: UUID? = nil) -> MessageWatchContext {
        MessageWatchContext(
            brand: sample.brand,
            model: sample.model,
            reference: sample.referenceNumber,
            artworkStyle: sample.artworkStyle,
            marketValueCents: sample.estimatedMarketValueCents,
            feedPostID: feedPostID
        )
    }
}

/// One 1:1 collector conversation. Messages live beside the thread so a later
/// Realtime subscription can stream `DirectMessage` rows without rewriting views.
struct MessageThread: Identifiable, Codable, Hashable {
    var id: UUID
    var collector: MessageCollector
    var watchContext: MessageWatchContext?
    var unreadCount: Int
    var lastMessagePreview: String
    var lastMessageAt: Date
    var createdAt: Date
    var updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case collector
        case watchContext = "watch_context"
        case unreadCount = "unread_count"
        case lastMessagePreview = "last_message_preview"
        case lastMessageAt = "last_message_at"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    var hasUnread: Bool { unreadCount > 0 }
}

/// A single chat line. `senderID` is the current collector or the thread peer.
struct DirectMessage: Identifiable, Codable, Hashable {
    var id: UUID
    var threadID: UUID
    var senderID: UUID
    var body: String
    var createdAt: Date
    /// Emoji reactions keyed by collector id. Missing on older payloads.
    var reactions: [String: String]
    /// Local send state. Server rows decode as `.sent`.
    var delivery: MessageDelivery

    enum CodingKeys: String, CodingKey {
        case id
        case threadID = "thread_id"
        case senderID = "sender_id"
        case body
        case createdAt = "created_at"
        case reactions
        case delivery
    }

    init(
        id: UUID,
        threadID: UUID,
        senderID: UUID,
        body: String,
        createdAt: Date,
        reactions: [String: String] = [:],
        delivery: MessageDelivery = .sent
    ) {
        self.id = id
        self.threadID = threadID
        self.senderID = senderID
        self.body = body
        self.createdAt = createdAt
        self.reactions = reactions
        self.delivery = delivery
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        threadID = try container.decode(UUID.self, forKey: .threadID)
        senderID = try container.decode(UUID.self, forKey: .senderID)
        body = try container.decode(String.self, forKey: .body)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        reactions = try container.decodeIfPresent([String: String].self, forKey: .reactions) ?? [:]
        delivery = try container.decodeIfPresent(MessageDelivery.self, forKey: .delivery) ?? .sent
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(threadID, forKey: .threadID)
        try container.encode(senderID, forKey: .senderID)
        try container.encode(body, forKey: .body)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(reactions, forKey: .reactions)
        try container.encode(delivery, forKey: .delivery)
    }

    func isOutgoing(currentUserID: UUID) -> Bool {
        senderID == currentUserID
    }
}

enum MessagingError: Error, Equatable {
    case emptyMessage
    case threadNotFound
    case messageNotFound
    case blocked
    case sendFailed
}

enum MessageDelivery: String, Codable, Hashable {
    case sent
    case pending
    case failed
}

enum MessageConversation {
    static let reactionChoices = ["❤️", "🔥", "😂", "⌚"]
    static let starters = [
        "What are you wearing today?",
        "Any new pickups this month?",
        "Want to compare notes on a grail?"
    ]
}
