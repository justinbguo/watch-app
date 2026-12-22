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
    /// Client-only handle shown on Profile and feed cards. `profiles` has no handle column yet.
    var handle: String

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
        case handle
    }

    init(
        id: UUID,
        displayName: String?,
        avatarURL: String?,
        bio: String?,
        inviteCode: String,
        onboardingWatchCount: String?,
        favoriteMakers: [String],
        preferredPriceMinCents: Int?,
        preferredPriceMaxCents: Int?,
        preferredCaseWidthMm: Double?,
        preferredColors: [String],
        showCollectionValue: Bool,
        feedUnlockedAt: Date?,
        createdAt: Date,
        updatedAt: Date,
        handle: String = Profile.defaultHandle
    ) {
        self.id = id
        self.displayName = displayName
        self.avatarURL = avatarURL
        self.bio = bio
        self.inviteCode = inviteCode
        self.onboardingWatchCount = onboardingWatchCount
        self.favoriteMakers = favoriteMakers
        self.preferredPriceMinCents = preferredPriceMinCents
        self.preferredPriceMaxCents = preferredPriceMaxCents
        self.preferredCaseWidthMm = preferredCaseWidthMm
        self.preferredColors = preferredColors
        self.showCollectionValue = showCollectionValue
        self.feedUnlockedAt = feedUnlockedAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.handle = handle
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        displayName = try container.decodeIfPresent(String.self, forKey: .displayName)
        avatarURL = try container.decodeIfPresent(String.self, forKey: .avatarURL)
        bio = try container.decodeIfPresent(String.self, forKey: .bio)
        inviteCode = try container.decode(String.self, forKey: .inviteCode)
        onboardingWatchCount = try container.decodeIfPresent(String.self, forKey: .onboardingWatchCount)
        favoriteMakers = try container.decodeIfPresent([String].self, forKey: .favoriteMakers) ?? []
        preferredPriceMinCents = try container.decodeIfPresent(Int.self, forKey: .preferredPriceMinCents)
        preferredPriceMaxCents = try container.decodeIfPresent(Int.self, forKey: .preferredPriceMaxCents)
        preferredCaseWidthMm = try container.decodeIfPresent(Double.self, forKey: .preferredCaseWidthMm)
        preferredColors = try container.decodeIfPresent([String].self, forKey: .preferredColors) ?? []
        showCollectionValue = try container.decodeIfPresent(Bool.self, forKey: .showCollectionValue) ?? false
        feedUnlockedAt = try container.decodeIfPresent(Date.self, forKey: .feedUnlockedAt)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        handle = try container.decodeIfPresent(String.self, forKey: .handle) ?? Profile.defaultHandle
    }

    static let defaultHandle = "@collector"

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
        updatedAt: Date(),
        handle: "@justin"
    )

    var resolvedDisplayName: String {
        let trimmed = displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "Collector" : trimmed
    }

    var resolvedHandle: String {
        Profile.normalizedHandle(handle)
    }

    static func normalizedHandle(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let stripped = trimmed.hasPrefix("@") ? String(trimmed.dropFirst()) : trimmed
        let allowed = stripped.filter { $0.isLetter || $0.isNumber || $0 == "." || $0 == "_" }
        if allowed.isEmpty {
            return defaultHandle
        }
        return "@\(allowed)"
    }

    static func makeInviteCode() -> String {
        String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(8)).lowercased()
    }
}

/// Local profile snapshot used by the Profile tab. Stats are computed, not stored in Postgres.
struct UserProfile: Codable, Hashable {
    var profile: Profile
    var watchCount: Int
    var portfolioValueCents: Int
    var wearCount: Int
    var referralsCount: Int
    var requiredReferralCount: Int
    var tierName: String

    var friendsInvitedLabel: String {
        "\(referralsCount)/\(requiredReferralCount)"
    }
}

/// One Profile pop-up at a time. A single `customPopup(item:)` presenter avoids
/// dropped presentations from stacked modifiers on the tab shell.
enum ProfilePresentedSheet: String, Identifiable, Equatable {
    case editProfile

    var id: String { rawValue }
}
