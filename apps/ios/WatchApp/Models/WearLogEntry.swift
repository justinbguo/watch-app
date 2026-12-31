import Foundation

/// Wear history. `LocalWatchAppService` writes these to the on-device JSON store first.
/// `CloudSync` copies them to `public.wear_logs`. `feedPostID` stays on the device:
/// `FeedSync` owns the wear-to-post link.
struct WearLogEntry: Identifiable, Codable, Hashable {
    var id: UUID
    var watchID: UUID
    var wornOn: Date
    var createdAt: Date
    var note: String?
    var photoPath: String? = nil
    /// The Feed post made from this wear. Later edits update that post.
    var feedPostID: UUID? = nil

    enum CodingKeys: String, CodingKey {
        case id
        case watchID = "watch_id"
        case wornOn = "worn_on"
        case createdAt = "created_at"
        case note
        case photoPath = "photo_path"
        case feedPostID = "feed_post_id"
    }
}
