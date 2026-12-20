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
    var rating: Int?
    var description: String?
    var createdAt: Date
    var updatedAt: Date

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
