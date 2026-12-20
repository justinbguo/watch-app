import Foundation

struct WishlistItem: Identifiable, Codable, Hashable {
    var id: UUID
    var userID: UUID
    var brand: String?
    var model: String?
    var reference: String?
    var photoURL: String?
    var estimatedPriceCents: Int?
    var currencyCode: String
    var rating: Int?
    var notes: String?
    var createdAt: Date
    var updatedAt: Date
    /// Client-only rank. `wishlist_items` has no rank column in `0001_initial_schema.sql`.
    var rank: Int
    /// Client-only artwork used by local sample catalog picks.
    var artworkStyle: WatchArtworkStyle

    enum CodingKeys: String, CodingKey {
        case id
        case userID = "user_id"
        case brand
        case model
        case reference
        case photoURL = "photo_url"
        // Postgres stores numeric(12, 2) dollars; Swift keeps integer cents.
        case estimatedPriceCents = "estimated_price"
        // Client-only until a currency column lands in a migration.
        case currencyCode = "currency_code"
        case rating
        case notes
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        // Client-only until a rank column lands in a migration.
        case rank
        // Client-only artwork used by local sample catalog picks.
        case artworkStyle = "artwork_style"
    }

    var displayName: String {
        let name = [brand, model].compactMap { $0 }.joined(separator: " ")
        return name.isEmpty ? "Untitled watch" : name
    }

    init(
        id: UUID,
        userID: UUID,
        brand: String?,
        model: String?,
        reference: String?,
        photoURL: String?,
        estimatedPriceCents: Int?,
        currencyCode: String,
        rating: Int?,
        notes: String?,
        createdAt: Date,
        updatedAt: Date,
        rank: Int = 0,
        artworkStyle: WatchArtworkStyle = .generic
    ) {
        self.id = id
        self.userID = userID
        self.brand = brand
        self.model = model
        self.reference = reference
        self.photoURL = photoURL
        self.estimatedPriceCents = estimatedPriceCents
        self.currencyCode = currencyCode
        self.rating = rating
        self.notes = notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.rank = rank
        self.artworkStyle = artworkStyle
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        userID = try container.decode(UUID.self, forKey: .userID)
        brand = try container.decodeIfPresent(String.self, forKey: .brand)
        model = try container.decodeIfPresent(String.self, forKey: .model)
        reference = try container.decodeIfPresent(String.self, forKey: .reference)
        photoURL = try container.decodeIfPresent(String.self, forKey: .photoURL)
        estimatedPriceCents = try container.decodeIfPresent(Int.self, forKey: .estimatedPriceCents)
        currencyCode = try container.decodeIfPresent(String.self, forKey: .currencyCode) ?? CurrencyMath.usd
        rating = try container.decodeIfPresent(Int.self, forKey: .rating)
        notes = try container.decodeIfPresent(String.self, forKey: .notes)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        rank = try container.decodeIfPresent(Int.self, forKey: .rank) ?? 0
        artworkStyle = try container.decodeIfPresent(WatchArtworkStyle.self, forKey: .artworkStyle) ?? .generic
    }

    static func sampleRecommendation(ownerID: UUID) -> WishlistItem {
        WishlistItem(
            id: UUID(),
            userID: ownerID,
            brand: "Grand Seiko",
            model: "Snowflake",
            reference: "SBGA211",
            photoURL: nil,
            estimatedPriceCents: 580_000,
            currencyCode: CurrencyMath.usd,
            rating: nil,
            notes: "Ranked from onboarding makers and price range.",
            createdAt: Date(),
            updatedAt: Date(),
            rank: 0,
            artworkStyle: .generic
        )
    }
}

struct WishlistDraft: Hashable {
    var brand: String
    var model: String
    var reference: String
    var estimatedPriceCents: Int?
    var notes: String?
    var artworkStyle: WatchArtworkStyle
    var catalogID: String?
}

struct MoveToCollectionDraft: Hashable {
    var costCents: Int?
    var hasBox: Bool?
    var hasPapers: Bool?
    var monthBought: Date
    var personalNotes: String?
}
