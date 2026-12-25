import Foundation

/// Client-only comment. `0001_initial_schema.sql` has no comment table yet.
struct FeedComment: Identifiable, Codable, Hashable {
    static let characterLimit = 500

    var id: UUID
    var postID: UUID
    /// The top-level comment this replies to. Threads are one level deep, so a
    /// reply to a reply points at the same top-level comment.
    var parentID: UUID?
    var author: MessageCollector
    var body: String
    var createdAt: Date
    var likeCount: Int = 0
    var likedByMe: Bool = false

    enum CodingKeys: String, CodingKey {
        case id
        case postID = "post_id"
        case parentID = "parent_id"
        case author
        case body
        case createdAt = "created_at"
        case likeCount = "like_count"
        case likedByMe = "liked_by_me"
    }
}

/// A top-level comment and its replies, both oldest first.
struct CommentThread: Identifiable, Hashable {
    static let collapsedReplyCount = 2

    var root: FeedComment
    var replies: [FeedComment]

    var id: UUID { root.id }

    func visibleReplies(expanded: Bool) -> [FeedComment] {
        expanded ? replies : Array(replies.prefix(Self.collapsedReplyCount))
    }

    static func threads(from comments: [FeedComment]) -> [CommentThread] {
        let sorted = comments.sorted { $0.createdAt < $1.createdAt }
        let replies = Dictionary(grouping: sorted.filter { $0.parentID != nil }, by: \.parentID)
        return sorted
            .filter { $0.parentID == nil }
            .map { CommentThread(root: $0, replies: replies[$0.id] ?? []) }
    }
}

enum Mentions {
    struct Match: Equatable {
        var range: Range<String.Index>
        /// Normalized, with the leading `@`.
        var handle: String
    }

    static let suggestionLimit = 4

    private static let mention = try! NSRegularExpression(
        pattern: #"(?<![\p{L}\p{N}._@])@[\p{L}\p{N}._]+"#
    )
    private static let openMention = try! NSRegularExpression(
        pattern: #"(?<![\p{L}\p{N}._@])@[\p{L}\p{N}._]*$"#
    )

    /// Handles may contain periods, so a period that ends a sentence is trimmed.
    static func matches(in text: String) -> [Match] {
        mention.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { result in
            guard var range = Range(result.range, in: text) else { return nil }
            while text[range].hasSuffix(".") {
                range = range.lowerBound..<text.index(before: range.upperBound)
            }
            guard text[range].count > 1 else { return nil }
            return Match(range: range, handle: Profile.normalizedHandle(String(text[range])))
        }
    }

    /// The handle being typed at the end of the draft, without `@`.
    static func openQuery(in draft: String) -> String? {
        openRange(in: draft).map { String(draft[$0].dropFirst()).lowercased() }
    }

    static func completing(_ draft: String, with handle: String) -> String {
        guard let range = openRange(in: draft) else { return draft }
        return draft.replacingCharacters(in: range, with: "\(handle) ")
    }

    /// Collectors in the conversation come first.
    static func suggestions(
        for draft: String,
        from collectors: [MessageCollector],
        participants: Set<UUID>
    ) -> [MessageCollector] {
        guard let query = openQuery(in: draft) else { return [] }
        let matching = collectors.filter { collector in
            query.isEmpty
                || collector.resolvedHandle.dropFirst().hasPrefix(query)
                || collector.resolvedDisplayName.lowercased().split(separator: " ").contains { $0.hasPrefix(query) }
        }
        let inThread = matching.filter { participants.contains($0.id) }
        let others = matching.filter { !participants.contains($0.id) }
        return Array((inThread + others).prefix(suggestionLimit))
    }

    private static func openRange(in draft: String) -> Range<String.Index>? {
        openMention
            .firstMatch(in: draft, range: NSRange(draft.startIndex..., in: draft))
            .flatMap { Range($0.range, in: draft) }
    }
}
