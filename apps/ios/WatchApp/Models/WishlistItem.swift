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

    enum CodingKeys: String, CodingKey {
        case id
        case userID = "user_id"
        case brand
        case model
        case reference
        case photoURL = "photo_url"
        case estimatedPriceCents = "estimated_price_cents"
        case currencyCode = "currency_code"
        case rating
        case notes
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    var displayName: String {
        [brand, model].compactMap { $0 }.joined(separator: " ")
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
            updatedAt: Date()
        )
    }
}
