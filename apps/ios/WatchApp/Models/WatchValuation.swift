import Foundation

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
        case estimatedValueCents = "estimated_value_cents"
        case currency
        case source
        case isSample = "is_sample"
        case createdAt = "created_at"
    }
}
