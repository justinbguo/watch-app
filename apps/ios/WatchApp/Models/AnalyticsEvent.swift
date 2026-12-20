import Foundation

struct AnalyticsEvent: Codable, Hashable {
    var id: UUID
    var userID: UUID?
    var name: String
    var properties: [String: String]
    var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case userID = "user_id"
        case name
        case properties
        case createdAt = "created_at"
    }

    init(
        id: UUID = UUID(),
        userID: UUID? = nil,
        name: String,
        properties: [String: String] = [:],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.userID = userID
        self.name = name
        self.properties = properties
        self.createdAt = createdAt
    }
}
