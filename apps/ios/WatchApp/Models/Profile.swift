import Foundation

struct Profile: Identifiable, Codable, Hashable {
    var id: UUID
    var displayName: String?
    var avatarURL: String?
    var bio: String?
    var inviteCode: String
    var onboardingWatchCount: String?
    var favoriteMakers: [String]
    var preferredPriceMin: Decimal?
    var preferredPriceMax: Decimal?
    var preferredCaseWidthMm: Decimal?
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
        case preferredPriceMin = "preferred_price_min"
        case preferredPriceMax = "preferred_price_max"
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
        onboardingWatchCount: "2-5",
        favoriteMakers: ["Omega", "Grand Seiko"],
        preferredPriceMin: 2000,
        preferredPriceMax: 12000,
        preferredCaseWidthMm: 39,
        preferredColors: ["black", "blue"],
        showCollectionValue: false,
        feedUnlockedAt: nil,
        createdAt: Date(),
        updatedAt: Date()
    )
}
