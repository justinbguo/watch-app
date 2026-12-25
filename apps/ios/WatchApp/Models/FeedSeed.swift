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

    static let maya = MessageCollector(id: mayaID, displayName: "Maya Chen", handle: "@maya.wrist")
    static let julian = MessageCollector(id: julianID, displayName: "Julian Park", handle: "@julian.collects")
    static let elena = MessageCollector(id: elenaID, displayName: "Elena Rossi", handle: "@elena.daily")
    static let noah = MessageCollector(id: noahID, displayName: "Noah Alvarez", handle: "@noah.keeps")

    static let profiles: [CollectorProfile] = [
        makeProfile(
            maya,
            bio: "One watch on, two in the box. Mostly steel sports.",
            watches: [SampleWatchCatalog.rolexSubmariner, SampleWatchCatalog.grandSeikoSnowflake, SampleWatchCatalog.casioGShock],
            wishlist: [SampleWatchCatalog.patekNautilus, SampleWatchCatalog.iwcPortugieser],
            wearing: SampleWatchCatalog.grandSeikoSnowflake
        ),
        makeProfile(
            julian,
            bio: "Chronographs and the stories behind them.",
            watches: [SampleWatchCatalog.omegaSpeedmaster, SampleWatchCatalog.tagHeuerMonaco, SampleWatchCatalog.breitlingNavitimer],
            wishlist: [SampleWatchCatalog.iwcPortugieser, SampleWatchCatalog.jlcReverso],
            wearing: SampleWatchCatalog.breitlingNavitimer
        ),
        makeProfile(
            elena,
            bio: "Daily wearer. If it can't take a scratch, it stays home.",
            watches: [SampleWatchCatalog.tudorBlackBay58, SampleWatchCatalog.seikoSKX],
            wishlist: [SampleWatchCatalog.paneraiLuminor]
        ),
        makeProfile(
            noah,
            bio: "Shaped cases, short straps, long lunches.",
            watches: [SampleWatchCatalog.cartierSantos, SampleWatchCatalog.jlcReverso],
            wishlist: [SampleWatchCatalog.apRoyalOak, SampleWatchCatalog.grandSeikoSnowflake],
            wearing: SampleWatchCatalog.cartierSantos
        )
    ]

    /// Sample collectors follow each other. None follows you until you add one.
    static func follows(now: Date = Date()) -> [Follow] {
        [
            (mayaID, julianID), (mayaID, elenaID),
            (julianID, mayaID),
            (elenaID, mayaID), (elenaID, noahID),
            (noahID, mayaID), (noahID, elenaID)
        ].map { Follow(followerID: $0.0, followeeID: $0.1, createdAt: now) }
    }

    /// Comments are timed from their post, so stores seeded by an older build
    /// still read in order.
    static func comments(for posts: [FeedPost]) -> [FeedComment] {
        let created = Dictionary(posts.map { ($0.id, $0.createdAt) }, uniquingKeysWith: { first, _ in first })
        return commentLines.compactMap { line in
            guard let postedAt = created[line.postID] else { return nil }
            return FeedComment(
                id: commentID(line.number),
                postID: line.postID,
                parentID: line.parent.map(commentID),
                author: line.author,
                body: line.body,
                createdAt: postedAt.addingTimeInterval(TimeInterval(line.minutesAfterPost * 60)),
                likeCount: line.likes
            )
        }
    }

    private struct CommentLine {
        var number: Int
        var postID: UUID
        var parent: Int? = nil
        var author: MessageCollector
        var minutesAfterPost: Int
        var likes: Int
        var body: String
    }

    private static let commentLines: [CommentLine] = [
        CommentLine(number: 1, postID: mayaPostID, author: julian, minutesAfterPost: 12, likes: 4,
                    body: "No date is the right call. How is the bracelet after a full week?"),
        CommentLine(number: 2, postID: mayaPostID, parent: 1, author: maya, minutesAfterPost: 19, likes: 2,
                    body: "@julian.collects Settled in. I took one link out and left the clasp alone."),
        CommentLine(number: 3, postID: mayaPostID, parent: 1, author: elena, minutesAfterPost: 31, likes: 1,
                    body: "@maya.wrist Same here, one link and done."),
        CommentLine(number: 4, postID: mayaPostID, parent: 1, author: noah, minutesAfterPost: 44, likes: 0,
                    body: "Now I need to go resize mine."),
        CommentLine(number: 5, postID: mayaPostID, author: noah, minutesAfterPost: 58, likes: 3,
                    body: "Sunday light on a black dial never misses."),
        CommentLine(number: 6, postID: julianPostID, author: maya, minutesAfterPost: 25, likes: 5,
                    body: "Hesalite has a warmth sapphire can't copy."),
        CommentLine(number: 7, postID: julianPostID, parent: 6, author: julian, minutesAfterPost: 40, likes: 2,
                    body: "@maya.wrist Scratches and all. Polish comes out twice a year."),
        CommentLine(number: 8, postID: elenaPostID, author: noah, minutesAfterPost: 65, likes: 1,
                    body: "39 mm is the sweet spot. Does it slide under a cuff?"),
        CommentLine(number: 9, postID: elenaPostID, parent: 8, author: elena, minutesAfterPost: 80, likes: 1,
                    body: "@noah.keeps Easily. The case is thinner than it looks."),
        CommentLine(number: 10, postID: noahPostID, author: elena, minutesAfterPost: 90, likes: 2,
                    body: "Linen and a square case. Noted.")
    ]

    private static func commentID(_ number: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-0000-0000-00000000d%03d", number))!
    }

    private static func makeProfile(
        _ collector: MessageCollector,
        bio: String,
        watches: [SampleWatchReference],
        wishlist: [SampleWatchReference],
        wearing: SampleWatchReference? = nil
    ) -> CollectorProfile {
        CollectorProfile(
            collector: collector,
            bio: bio,
            watches: watches.map(CollectorWatch.init(sample:)),
            wishlist: wishlist.map(CollectorWatch.init(sample:)),
            collectionValueCents: watches.reduce(0) { $0 + $1.estimatedMarketValueCents },
            wearingToday: wearing.map(CollectorWatch.init(sample:))
        )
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
enum FeedSection: String, CaseIterable, Identifiable {
    case forYou = "For you"
    case following = "Following"

    var id: String { rawValue }

    func posts(_ posts: [FeedPost], followedIDs: Set<UUID>) -> [FeedPost] {
        self == .forYou ? posts : posts.filter { followedIDs.contains($0.authorID) }
    }
}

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

    /// Posts a collector may open. Links from profiles and notifications must
    /// not reach a post the locked Feed hides.
    static func openablePosts(_ posts: [FeedPost], unlocked: Bool, viewerID: UUID) -> [FeedPost] {
        guard !unlocked else { return posts }
        let previewIDs = Set(previewPosts(posts, unlocked: false).map(\.id))
        return posts.filter { previewIDs.contains($0.id) || $0.authorID == viewerID }
    }
}
