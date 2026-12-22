import Foundation

enum FeedSeed {
    static let mayaID = UUID(uuidString: "00000000-0000-0000-0000-00000000f001")!
    static let julianID = UUID(uuidString: "00000000-0000-0000-0000-00000000f002")!
    static let elenaID = UUID(uuidString: "00000000-0000-0000-0000-00000000f003")!
    static let noahID = UUID(uuidString: "00000000-0000-0000-0000-00000000f004")!

    static let mayaPostID = UUID(uuidString: "00000000-0000-0000-0000-00000000a001")!
    static let julianPostID = UUID(uuidString: "00000000-0000-0000-0000-00000000a002")!
    static let elenaPostID = UUID(uuidString: "00000000-0000-0000-0000-00000000a003")!
    static let noahPostID = UUID(uuidString: "00000000-0000-0000-0000-00000000a004")!

    static func posts(now: Date = Date()) -> [FeedPost] {
        [
            makePost(
                id: mayaPostID,
                authorID: mayaID,
                name: "Maya Chen",
                handle: "@maya.wrist",
                watchName: "Rolex Submariner",
                artwork: .submariner,
                caption: "Black dial, no date, and a quiet Sunday. The 124060 still feels like the right daily.",
                ratingTenths: 92,
                likeCount: 18,
                hoursAgo: 3,
                now: now
            ),
            makePost(
                id: julianPostID,
                authorID: julianID,
                name: "Julian Park",
                handle: "@julian.collects",
                watchName: "Omega Speedmaster Professional",
                artwork: .speedmaster,
                caption: "Hesalite, evening light, and the bracelet I finally sized. Moonwatch weather.",
                ratingTenths: 88,
                likeCount: 11,
                hoursAgo: 9,
                now: now
            ),
            makePost(
                id: elenaPostID,
                authorID: elenaID,
                name: "Elena Rossi",
                handle: "@elena.daily",
                watchName: "Tudor Black Bay 58",
                artwork: .blackBay,
                caption: "Burgundy bezel against a wool cuff. Wears smaller than the spec sheet suggests.",
                ratingTenths: 86,
                likeCount: 7,
                hoursAgo: 20,
                now: now
            ),
            makePost(
                id: noahPostID,
                authorID: noahID,
                name: "Noah Alvarez",
                handle: "@noah.keeps",
                watchName: "Cartier Santos Medium",
                artwork: .santos,
                caption: "Squared case, warm steel, and a linen shirt. The Santos is the dress watch that still takes a weekend.",
                ratingTenths: 90,
                likeCount: 14,
                hoursAgo: 30,
                now: now
            )
        ]
    }

    private static func makePost(
        id: UUID,
        authorID: UUID,
        name: String,
        handle: String,
        watchName: String,
        artwork: WatchArtworkStyle,
        caption: String,
        ratingTenths: Int,
        likeCount: Int,
        hoursAgo: Int,
        now: Date
    ) -> FeedPost {
        let created = Calendar.current.date(byAdding: .hour, value: -hoursAgo, to: now) ?? now
        return FeedPost(
            id: id,
            authorID: authorID,
            watchID: nil,
            wishlistItemID: nil,
            imageURL: nil,
            rating: FeedRating.schemaRating(fromTenths: ratingTenths),
            description: caption,
            createdAt: created,
            updatedAt: created,
            authorDisplayName: name,
            authorHandle: handle,
            watchName: watchName,
            artworkStyle: artwork,
            photoPath: nil,
            ratingTenths: ratingTenths,
            likeCount: likeCount,
            likedByMe: false
        )
    }
}

/// Locked Feed shows a short preview of real collector posts, then an invite overlay.
enum FeedPreviewGate {
    static let previewPostLimit = 3

    static func isUnlocked(friendsJoined: Int, requiredCount: Int) -> Bool {
        friendsJoined >= requiredCount
    }

    static func previewPosts<Post>(_ posts: [Post], unlocked: Bool) -> [Post] {
        unlocked ? posts : Array(posts.prefix(previewPostLimit))
    }

    static func teaserPosts<Post>(_ posts: [Post], unlocked: Bool) -> [Post] {
        unlocked ? [] : Array(posts.dropFirst(previewPostLimit))
    }

    static func shouldPresentOverlay(
        unlocked: Bool,
        scrolledPastPreview: Bool,
        dismissedUntilPreviewLeaves: Bool,
        tabActive: Bool = true
    ) -> Bool {
        tabActive && !unlocked && scrolledPastPreview && !dismissedUntilPreviewLeaves
    }

    /// Overlay presentation can relayout the preview trigger. Only refresh
    /// scroll / dismiss state while the invite card is closed.
    static func shouldRefreshPreviewTrigger(overlayVisible: Bool) -> Bool {
        !overlayVisible
    }
}
