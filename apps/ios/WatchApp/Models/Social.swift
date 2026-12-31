import Foundation

struct Invite: Identifiable, Codable, Hashable {
    var id: UUID
    var inviterID: UUID
    var inviteeID: UUID?
    var inviteCode: String
    var status: Status
    var createdAt: Date
    var acceptedAt: Date?

    enum Status: String, Codable, Hashable {
        case pending
        case accepted
        case expired
    }

    enum CodingKeys: String, CodingKey {
        case id
        case inviterID = "inviter_id"
        case inviteeID = "invitee_id"
        case inviteCode = "invite_code"
        case status
        case createdAt = "created_at"
        case acceptedAt = "accepted_at"
    }
}

/// Local referral record. Maps to `invites` plus a client-only display name.
struct Referral: Identifiable, Codable, Hashable {
    var id: UUID
    var inviterID: UUID
    var inviteeID: UUID?
    var inviteCode: String
    var status: Invite.Status
    var createdAt: Date
    var acceptedAt: Date?
    var inviteeDisplayName: String?

    enum CodingKeys: String, CodingKey {
        case id
        case inviterID = "inviter_id"
        case inviteeID = "invitee_id"
        case inviteCode = "invite_code"
        case status
        case createdAt = "created_at"
        case acceptedAt = "accepted_at"
        case inviteeDisplayName = "invitee_display_name"
    }

    var asInvite: Invite {
        Invite(
            id: id,
            inviterID: inviterID,
            inviteeID: inviteeID,
            inviteCode: inviteCode,
            status: status,
            createdAt: createdAt,
            acceptedAt: acceptedAt
        )
    }
}

struct Friendship: Identifiable, Codable, Hashable {
    var id: UUID
    var requesterID: UUID
    var addresseeID: UUID
    var status: Status
    var createdAt: Date
    var updatedAt: Date

    enum Status: String, Codable, Hashable {
        case pending
        case accepted
        case declined
    }

    enum CodingKeys: String, CodingKey {
        case id
        case requesterID = "requester_id"
        case addresseeID = "addressee_id"
        case status
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

struct FeedPost: Identifiable, Codable, Hashable {
    var id: UUID
    var authorID: UUID
    var watchID: UUID?
    var wishlistItemID: UUID?
    var imageURL: String?
    /// Schema `smallint` 1...10. Local ratings also keep tenths for 0.0...10.0 display.
    var rating: Int?
    var description: String?
    var createdAt: Date
    var updatedAt: Date
    /// Client-only author name for the local feed.
    var authorDisplayName: String?
    /// Client-only author handle for the local feed.
    var authorHandle: String?
    /// Client-only watch title shown on the card.
    var watchName: String?
    /// Client-only artwork used when no photo is attached.
    var artworkStyle: WatchArtworkStyle?
    /// Client-only local photo filename.
    var photoPath: String?
    /// Client-only rating in tenths, 0...100, so 8.4 stores as 84.
    var ratingTenths: Int?
    /// Client-only like count for the local feed.
    var likeCount: Int
    /// Client-only like state for the current collector.
    var likedByMe: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case authorID = "author_id"
        case watchID = "watch_id"
        case wishlistItemID = "wishlist_item_id"
        case imageURL = "image_url"
        case rating
        case description
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case authorDisplayName = "author_display_name"
        case authorHandle = "author_handle"
        case watchName = "watch_name"
        case artworkStyle = "artwork_style"
        case photoPath = "photo_path"
        case ratingTenths = "rating_tenths"
        case likeCount = "like_count"
        case likedByMe = "liked_by_me"
    }

    init(
        id: UUID,
        authorID: UUID,
        watchID: UUID?,
        wishlistItemID: UUID?,
        imageURL: String?,
        rating: Int?,
        description: String?,
        createdAt: Date,
        updatedAt: Date,
        authorDisplayName: String? = nil,
        authorHandle: String? = nil,
        watchName: String? = nil,
        artworkStyle: WatchArtworkStyle? = nil,
        photoPath: String? = nil,
        ratingTenths: Int? = nil,
        likeCount: Int = 0,
        likedByMe: Bool = false
    ) {
        self.id = id
        self.authorID = authorID
        self.watchID = watchID
        self.wishlistItemID = wishlistItemID
        self.imageURL = imageURL
        self.rating = rating
        self.description = description
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.authorDisplayName = authorDisplayName
        self.authorHandle = authorHandle
        self.watchName = watchName
        self.artworkStyle = artworkStyle
        self.photoPath = photoPath
        self.ratingTenths = ratingTenths
        self.likeCount = likeCount
        self.likedByMe = likedByMe
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        authorID = try container.decode(UUID.self, forKey: .authorID)
        watchID = try container.decodeIfPresent(UUID.self, forKey: .watchID)
        wishlistItemID = try container.decodeIfPresent(UUID.self, forKey: .wishlistItemID)
        imageURL = try container.decodeIfPresent(String.self, forKey: .imageURL)
        rating = try container.decodeIfPresent(Int.self, forKey: .rating)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        authorDisplayName = try container.decodeIfPresent(String.self, forKey: .authorDisplayName)
        authorHandle = try container.decodeIfPresent(String.self, forKey: .authorHandle)
        watchName = try container.decodeIfPresent(String.self, forKey: .watchName)
        artworkStyle = try container.decodeIfPresent(WatchArtworkStyle.self, forKey: .artworkStyle)
        photoPath = try container.decodeIfPresent(String.self, forKey: .photoPath)
        ratingTenths = try container.decodeIfPresent(Int.self, forKey: .ratingTenths)
        likeCount = try container.decodeIfPresent(Int.self, forKey: .likeCount) ?? 0
        likedByMe = try container.decodeIfPresent(Bool.self, forKey: .likedByMe) ?? false
        if ratingTenths == nil, let rating {
            ratingTenths = rating * 10
        }
    }

    /// `nil` when the post carries no rating.
    var ratingLabel: String? {
        ratingTenths.map(FeedRating.label(tenths:))
    }

    var resolvedAuthorName: String {
        let trimmed = authorDisplayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "Collector" : trimmed
    }

    var resolvedHandle: String {
        Profile.normalizedHandle(authorHandle ?? Profile.defaultHandle)
    }

    var resolvedWatchName: String {
        let trimmed = watchName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "Wrist shot" : trimmed
    }
}

enum FeedRating {
    static let minimumTenths = 0
    static let maximumTenths = 100

    static func clampedTenths(_ value: Int) -> Int {
        min(max(value, minimumTenths), maximumTenths)
    }

    static func tenths(fromScore score: Double) -> Int {
        clampedTenths(Int((score * 10).rounded()))
    }

    static func score(fromTenths tenths: Int) -> Double {
        Double(clampedTenths(tenths)) / 10.0
    }

    static func label(tenths: Int) -> String {
        String(format: "%.1f", score(fromTenths: tenths))
    }

    /// Postgres `feed_posts.rating` is a 1...10 smallint. Zero stays local-only.
    static func schemaRating(fromTenths tenths: Int) -> Int? {
        let clamped = clampedTenths(tenths)
        if clamped == 0 { return nil }
        return min(10, max(1, Int((Double(clamped) / 10.0).rounded())))
    }
}

struct FeedPostDraft: Hashable {
    var watchID: UUID?
    var wishlistItemID: UUID?
    var watchName: String?
    var artworkStyle: WatchArtworkStyle?
    var photoData: Data?
    /// The photo an edited post already has. `photoData` replaces it.
    var keptPhotoPath: String?
    var caption: String
    /// `nil` posts without a rating.
    var ratingTenths: Int?
    /// Wear logs can post even before the 3-friend Feed unlock.
    var allowsWhileLocked: Bool = false

    static let wearFallbackCaption = "On the wrist today."

    static func wear(of watch: Watch, note: String?) -> FeedPostDraft {
        FeedPostDraft(
            watchID: watch.id,
            watchName: watch.displayName,
            artworkStyle: watch.artworkStyle,
            photoData: nil,
            caption: note ?? wearFallbackCaption,
            ratingTenths: nil,
            allowsWhileLocked: true
        )
    }
}

struct ContentReport: Identifiable, Codable, Hashable {
    var id: UUID
    var reporterID: UUID
    var targetType: TargetType
    var targetID: UUID
    var reason: String
    var details: String?
    var status: Status
    var createdAt: Date

    enum TargetType: String, Codable, Hashable {
        case post
        case comment
        case message
        case profile
    }

    enum Status: String, Codable, Hashable {
        case open
        case reviewing
        case resolved
        case dismissed
    }

    enum CodingKeys: String, CodingKey {
        case id
        case reporterID = "reporter_id"
        case targetType = "target_type"
        case targetID = "target_id"
        case reason
        case details
        case status
        case createdAt = "created_at"
    }

    static let postReasons = [
        "Spam or scam",
        "Harassment",
        "Inappropriate photo",
        "Misleading watch details",
        "Something else"
    ]

    static let collectorReasons = [
        "Spam or scam",
        "Harassment",
        "Hate or threats",
        "Something else"
    ]

    /// Bare SF Symbol for a report reason row.
    static func reasonSymbol(_ reason: String) -> String {
        switch reason {
        case "Spam or scam": return "exclamationmark.shield"
        case "Harassment": return "hand.raised"
        case "Hate or threats": return "exclamationmark.triangle"
        case "Inappropriate photo": return "photo"
        case "Misleading watch details": return "clock.badge.questionmark"
        default: return "ellipsis.circle"
        }
    }
}

struct UserBlock: Codable, Hashable {
    var blockerID: UUID
    var blockedID: UUID
    var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case blockerID = "blocker_id"
        case blockedID = "blocked_id"
        case createdAt = "created_at"
    }
}

/// Local blocked-user row. Maps to `user_blocks` plus display fields for the Profile list.
struct BlockedUser: Identifiable, Codable, Hashable {
    var blockerID: UUID
    var blockedID: UUID
    var createdAt: Date
    var displayName: String
    var handle: String

    var id: UUID { blockedID }

    enum CodingKeys: String, CodingKey {
        case blockerID = "blocker_id"
        case blockedID = "blocked_id"
        case createdAt = "created_at"
        case displayName = "display_name"
        case handle
    }

    var asUserBlock: UserBlock {
        UserBlock(blockerID: blockerID, blockedID: blockedID, createdAt: createdAt)
    }
}
