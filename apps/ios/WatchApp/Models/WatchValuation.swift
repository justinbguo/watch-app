import Foundation

enum WatchValueCopy {
    static let none = "No estimate yet"
    static let looking = "Looking for a price"
}

enum PriceReportCopy {
    static func link(hasPrice: Bool) -> String { hasPrice ? "How we got this price" : "Why is there no price?" }
}

struct WatchValuation: Identifiable, Codable, Hashable {
    var id: UUID
    var watchID: UUID
    var valuedAt: Date
    var estimatedValueCents: Int
    var currency: String
    var source: String
    var isSample: Bool
    var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case watchID = "watch_id"
        case valuedAt = "valued_at"
        // Postgres stores numeric(12, 2) dollars; Swift keeps integer cents.
        case estimatedValueCents = "estimated_value"
        case currency
        case source
        case isSample = "is_sample"
        case createdAt = "created_at"
    }
}
