import Foundation

/// Client-only activity row behind the Feed bell. No notification table exists yet.
struct FeedNotification: Identifiable, Codable, Hashable {
    var id: UUID
    var kind: Kind
    var actor: MessageCollector
    var postID: UUID
    var commentID: UUID?
    var createdAt: Date
    var isRead: Bool = false

    enum Kind: String, Codable, Hashable {
        case like
        case comment
        case reply
        case mention

        var action: String {
            switch self {
            case .like: return "liked your post"
            case .comment: return "commented on your post"
            case .reply: return "replied to your comment"
            case .mention: return "mentioned you in a comment"
            }
        }
    }

    enum CodingKeys: String, CodingKey {
        case id
        case kind
        case actor
        case postID = "post_id"
        case commentID = "comment_id"
        case createdAt = "created_at"
        case isRead = "is_read"
    }
}

/// Public view of a collector. It never carries prices or collection value.
struct CollectorProfile: Identifiable, Hashable {
    var collector: MessageCollector
    var bio: String?
    var watches: [CollectorWatch]

    var id: UUID { collector.id }
}

struct CollectorWatch: Identifiable, Hashable {
    var id: String
    var brand: String?
    var model: String?
    var reference: String?
    var artworkStyle: WatchArtworkStyle

    init(watch: Watch) {
        id = watch.id.uuidString
        brand = watch.brand
        model = watch.model
        reference = watch.reference
        artworkStyle = watch.artworkStyle
    }

    init(sample: SampleWatchReference) {
        id = sample.id
        brand = sample.brand
        model = sample.model
        reference = sample.referenceNumber
        artworkStyle = sample.artworkStyle
    }

    var title: String { WatchNameFormatting.displayTitle(brand: brand, model: model) }
}

/// What a collector can report. One sheet serves all three.
struct ReportTarget: Identifiable, Hashable {
    var type: ContentReport.TargetType
    var id: UUID

    var title: String {
        switch type {
        case .post: return "Report Post"
        case .comment: return "Report Comment"
        case .message: return "Report Message"
        case .profile: return "Report Profile"
        }
    }

    var reasons: [String] {
        type == .post ? ContentReport.postReasons : ContentReport.collectorReasons
    }
}

/// Decides when a locked Feed opens the invite tray. The content has a fixed
/// end, so the distance to that end is the same for every collector and device.
struct FeedGateWall: Equatable {
    /// Opens the tray this close to the end.
    static let triggerDistance: CGFloat = 48
    /// After a dismissal, scrolling this far back arms the wall again.
    static let rearmDistance: CGFloat = 120
    /// Pulling this far past the end opens the tray even right after a dismissal.
    static let pullDistance: CGFloat = 32
    /// Keeps a short feed from opening the tray before the collector scrolls.
    static let minimumScroll: CGFloat = 8

    private(set) var isArmed = true

    mutating func shouldPresent(offset: CGFloat, distanceToEnd: CGFloat) -> Bool {
        if distanceToEnd > Self.rearmDistance { isArmed = true }
        guard offset > Self.minimumScroll else { return false }
        if distanceToEnd <= -Self.pullDistance { return true }
        return isArmed && distanceToEnd <= Self.triggerDistance
    }

    mutating func dismiss() {
        isArmed = false
    }

    mutating func reset() {
        isArmed = true
    }
}

enum CompactTime {
    static func label(for date: Date, now: Date = Date()) -> String {
        let minutes = Int(max(0, now.timeIntervalSince(date)) / 60)
        switch minutes {
        case 0: return "now"
        case 1..<60: return "\(minutes)m"
        case 60..<1_440: return "\(minutes / 60)h"
        case 1_440..<10_080: return "\(minutes / 1_440)d"
        default: return "\(minutes / 10_080)w"
        }
    }
}
