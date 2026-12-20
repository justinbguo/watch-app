import Foundation

struct Entitlement: Codable, Hashable {
    var userID: UUID
    var tier: Tier
    var status: Status
    var productID: String?
    var expiresAt: Date?
    var source: String
    var updatedAt: Date

    enum Tier: String, Codable, Hashable {
        case free
        case standard
        case premium
    }

    enum Status: String, Codable, Hashable {
        case active
        case trialing
        case expired
        case canceled
    }

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case tier
        case status
        case productID = "product_id"
        case expiresAt = "expires_at"
        case source
        case updatedAt = "updated_at"
    }

    static func stub(userID: UUID) -> Entitlement {
        Entitlement(
            userID: userID,
            tier: .free,
            status: .active,
            productID: nil,
            expiresAt: nil,
            source: "system",
            updatedAt: Date()
        )
    }
}
