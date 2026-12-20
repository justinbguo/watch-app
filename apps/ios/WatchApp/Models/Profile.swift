import Foundation

struct Profile: Identifiable, Codable, Hashable {
    var id: UUID
    var displayName: String?
    var avatarURL: String?
    var bio: String?
    var inviteCode: String
    var onboardingWatchCount: String?
    var favoriteMakers: [String]
    var preferredPriceMinCents: Int?
    var preferredPriceMaxCents: Int?
    var preferredCaseWidthMm: Double?
    var preferredColors: [String]
    var showCollectionValue: Bool
    var feedUnlockedAt: Date?
    var createdAt: Date
    var updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case avatarURL = "avatar_url"
        case bio
        case inviteCode = "invite_code"
        case onboardingWatchCount = "onboarding_watch_count"
        case favoriteMakers = "favorite_makers"
        // Postgres stores numeric(12, 2) dollars; Swift keeps integer cents.
        case preferredPriceMinCents = "preferred_price_min"
        case preferredPriceMaxCents = "preferred_price_max"
        case preferredCaseWidthMm = "preferred_case_width_mm"
        case preferredColors = "preferred_colors"
        case showCollectionValue = "show_collection_value"
        case feedUnlockedAt = "feed_unlocked_at"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    static let stub = Profile(
        id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
        displayName: "Justin",
        avatarURL: nil,
        bio: "Collecting daily wear and a couple of grails.",
        inviteCode: "watch01",
        onboardingWatchCount: nil,
        favoriteMakers: [],
        preferredPriceMinCents: nil,
        preferredPriceMaxCents: nil,
        preferredCaseWidthMm: nil,
        preferredColors: [],
        showCollectionValue: false,
        feedUnlockedAt: nil,
        createdAt: Date(),
        updatedAt: Date()
    )
}
