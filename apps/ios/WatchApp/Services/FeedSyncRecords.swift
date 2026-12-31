import Foundation

struct RemoteInvitee: Codable, Equatable, Sendable {
    var inviteeID: UUID
    var displayName: String
    var handle: String?
    var acceptedAt: Date?

    enum CodingKeys: String, CodingKey {
        case inviteeID = "invitee_id"
        case displayName = "display_name"
        case handle
        case acceptedAt = "accepted_at"
    }
}

struct RemoteInviteGate: Codable, Equatable, Sendable {
    var inviteCode: String
    var acceptedCount: Int
    var feedUnlocked: Bool
    var feedUnlockedAt: Date?
    var invitees: [RemoteInvitee]

    enum CodingKeys: String, CodingKey {
        case inviteCode = "invite_code"
        case acceptedCount = "accepted_count"
        case feedUnlocked = "feed_unlocked"
        case feedUnlockedAt = "feed_unlocked_at"
        case invitees
    }
}

struct RemoteInviteRedemption: Codable, Equatable, Sendable {
    var inviteID: UUID
    var inviterID: UUID
    var inviterDisplayName: String
    var acceptedCount: Int
    var feedUnlocked: Bool

    enum CodingKeys: String, CodingKey {
        case inviteID = "invite_id"
        case inviterID = "inviter_id"
        case inviterDisplayName = "inviter_display_name"
        case acceptedCount = "accepted_count"
        case feedUnlocked = "feed_unlocked"
    }
}

struct RemoteFeedPost: Codable, Equatable, Sendable {
    var id: UUID
    var authorID: UUID
    var authorDisplayName: String
    var authorHandle: String?
    var watchID: UUID?
    var wishlistItemID: UUID?
    var watchName: String?
    var artworkStyle: String?
    var imageURL: String?
    var photoPath: String?
    var rating: Int?
    var ratingTenths: Int?
    var description: String?
    var likeCount: Int
    var commentCount: Int
    var likedByMe: Bool
    var createdAt: Date
    var updatedAt: Date
    var isFeedUnlocked: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case authorID = "author_id"
        case authorDisplayName = "author_display_name"
        case authorHandle = "author_handle"
        case watchID = "watch_id"
        case wishlistItemID = "wishlist_item_id"
        case watchName = "watch_name"
        case artworkStyle = "artwork_style"
        case imageURL = "image_url"
        case photoPath = "photo_path"
        case rating
        case ratingTenths = "rating_tenths"
        case description
        case likeCount = "like_count"
        case commentCount = "comment_count"
        case likedByMe = "liked_by_me"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case isFeedUnlocked = "is_feed_unlocked"
    }

    func asFeedPost() -> FeedPost {
        FeedPost(
            id: id,
            authorID: authorID,
            watchID: watchID,
            wishlistItemID: wishlistItemID,
            imageURL: imageURL,
            rating: rating,
            description: description,
            createdAt: createdAt,
            updatedAt: updatedAt,
            authorDisplayName: authorDisplayName,
            authorHandle: authorHandle,
            watchName: watchName,
            artworkStyle: artworkStyle.flatMap(WatchArtworkStyle.init(rawValue:)),
            photoPath: photoPath,
            ratingTenths: ratingTenths,
            likeCount: likeCount,
            likedByMe: likedByMe
        )
    }
}

struct RemoteFeedComment: Codable, Equatable, Sendable {
    var id: UUID
    var postID: UUID
    var parentID: UUID?
    var authorID: UUID
    var authorDisplayName: String
    var authorHandle: String?
    var body: String
    var likeCount: Int
    var likedByMe: Bool
    var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case postID = "post_id"
        case parentID = "parent_id"
        case authorID = "author_id"
        case authorDisplayName = "author_display_name"
        case authorHandle = "author_handle"
        case body
        case likeCount = "like_count"
        case likedByMe = "liked_by_me"
        case createdAt = "created_at"
    }

    func asFeedComment() -> FeedComment {
        FeedComment(
            id: id,
            postID: postID,
            parentID: parentID,
            author: MessageCollector(
                id: authorID,
                displayName: authorDisplayName,
                handle: authorHandle ?? Profile.defaultHandle
            ),
            body: body,
            createdAt: createdAt,
            likeCount: likeCount,
            likedByMe: likedByMe
        )
    }
}

/// Confirmed Feed rows. Local rows that are missing here still need to upload.
struct FeedSyncState: Codable, Hashable {
    var usesServerGate = false
    var confirmedPostIDs: Set<UUID> = []
    var confirmedCommentIDs: Set<UUID> = []
    var confirmedLikePostIDs: Set<UUID> = []
    var confirmedCommentLikeIDs: Set<UUID> = []
    var confirmedReportIDs: Set<UUID> = []
    var confirmedBlockedIDs: Set<UUID> = []
    var confirmedFolloweeIDs: Set<UUID> = []
    var confirmedRedeemedCodes: Set<String> = []
    var uploadedPhotoPaths: [UUID: String] = [:]
}

enum FeedIdentity {
    /// Social rows key off `profile.id`. After sign-in that id must match `auth.uid()`.
    static func adopt(_ userID: UUID, in store: inout LocalStore) {
        let previous = store.profile.id
        guard previous != userID else { return }
        store.profile.id = userID
        for index in store.feedPosts.indices where store.feedPosts[index].authorID == previous {
            store.feedPosts[index].authorID = userID
        }
        for index in store.comments.indices where store.comments[index].author.id == previous {
            store.comments[index].author.id = userID
        }
        for index in store.follows.indices where store.follows[index].followerID == previous {
            store.follows[index].followerID = userID
        }
        for index in store.reports.indices where store.reports[index].reporterID == previous {
            store.reports[index].reporterID = userID
        }
        for index in store.blockedUsers.indices where store.blockedUsers[index].blockerID == previous {
            store.blockedUsers[index].blockerID = userID
        }
        for index in store.referrals.indices where store.referrals[index].inviterID == previous {
            store.referrals[index].inviterID = userID
        }
        for index in store.watches.indices where store.watches[index].userID == previous {
            store.watches[index].userID = userID
        }
    }
}

enum FeedMerge {
    static let seedPostIDs: Set<UUID> = [
        FeedSeed.mayaPostID, FeedSeed.julianPostID, FeedSeed.elenaPostID, FeedSeed.noahPostID
    ]

    static func applyGate(_ gate: RemoteInviteGate, to store: inout LocalStore) {
        store.feedSync.usesServerGate = true
        store.profile.inviteCode = gate.inviteCode
        store.inviteGate.inviteCode = gate.inviteCode
        store.inviteGate.setAcceptedCount(gate.acceptedCount, inviteeIDs: gate.invitees.map(\.inviteeID))
        // Paid access can unlock the Feed without three invites. Do not stamp
        // feedUnlockedAt for that path, or a lapsed plan would stay unlocked.
        if gate.feedUnlockedAt != nil || gate.acceptedCount >= 3 {
            store.profile.feedUnlockedAt = gate.feedUnlockedAt ?? store.profile.feedUnlockedAt ?? Date()
        } else {
            store.profile.feedUnlockedAt = nil
        }
        store.referrals = gate.invitees.map { invitee in
            Referral(
                id: invitee.inviteeID,
                inviterID: store.profile.id,
                inviteeID: invitee.inviteeID,
                inviteCode: gate.inviteCode,
                status: .accepted,
                createdAt: invitee.acceptedAt ?? Date(),
                acceptedAt: invitee.acceptedAt,
                inviteeDisplayName: invitee.displayName
            )
        }
    }

    static func applyFeed(_ remote: [RemoteFeedPost], to store: inout LocalStore) {
        let pending = store.feedPosts.filter { post in
            post.authorID == store.profile.id && !store.feedSync.confirmedPostIDs.contains(post.id)
        }
        let pendingEdits = Dictionary(
            uniqueKeysWithValues: store.feedPosts
                .filter { $0.authorID == store.profile.id }
                .map { ($0.id, $0) }
        )
        var next = remote.map { row -> FeedPost in
            var post = row.asFeedPost()
            if post.authorID == store.profile.id, let local = pendingEdits[post.id],
               local.updatedAt > post.updatedAt {
                post.description = local.description
                post.photoPath = local.photoPath ?? post.photoPath
                post.ratingTenths = local.ratingTenths
                post.rating = local.rating
                post.watchName = local.watchName ?? post.watchName
            }
            if post.likedByMe {
                store.feedSync.confirmedLikePostIDs.insert(post.id)
            } else {
                store.feedSync.confirmedLikePostIDs.remove(post.id)
            }
            store.feedSync.confirmedPostIDs.insert(post.id)
            return post
        }
        let remoteIDs = Set(next.map(\.id))
        next.append(contentsOf: pending.filter { !remoteIDs.contains($0.id) })
        if next.contains(where: { !seedPostIDs.contains($0.id) }) {
            next.removeAll { seedPostIDs.contains($0.id) && $0.authorID != store.profile.id }
        } else if next.isEmpty {
            next = store.feedPosts.filter { seedPostIDs.contains($0.id) }
        }
        store.feedPosts = next
    }

    static func applyComments(_ remote: [RemoteFeedComment], to store: inout LocalStore) {
        let pending = store.comments.filter {
            $0.author.id == store.profile.id && !store.feedSync.confirmedCommentIDs.contains($0.id)
        }
        var next = remote.map { row -> FeedComment in
            store.feedSync.confirmedCommentIDs.insert(row.id)
            if row.likedByMe {
                store.feedSync.confirmedCommentLikeIDs.insert(row.id)
            } else {
                store.feedSync.confirmedCommentLikeIDs.remove(row.id)
            }
            return row.asFeedComment()
        }
        let remoteIDs = Set(next.map(\.id))
        next.append(contentsOf: pending.filter { !remoteIDs.contains($0.id) })
        if !remote.isEmpty {
            let seedAuthors: Set<UUID> = [FeedSeed.mayaID, FeedSeed.julianID, FeedSeed.elenaID, FeedSeed.noahID]
            next.removeAll { seedAuthors.contains($0.author.id) && !remoteIDs.contains($0.id) }
        }
        store.comments = next
    }
}
