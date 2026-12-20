import Foundation

struct Watch: Identifiable, Codable, Hashable {
    var id: UUID
    var userID: UUID
    var brand: String?
    var model: String?
    var reference: String?
    var cost: Decimal?
    var monthBought: Date?
    var hasBox: Bool?
    var hasPapers: Bool?
    var condition: String?
    var personalNotes: String?
    var photoPaths: [String]
    var identificationStatus: IdentificationStatus
    var identificationConfidence: Double?
    var createdAt: Date
    var updatedAt: Date

    enum IdentificationStatus: String, Codable, Hashable {
        case pending
        case identified
        case manual
        case failed
    }

    enum CodingKeys: String, CodingKey {
        case id
        case userID = "user_id"
        case brand
        case model
        case reference
        case cost
        case monthBought = "month_bought"
        case hasBox = "has_box"
        case hasPapers = "has_papers"
        case condition
        case personalNotes = "personal_notes"
        case photoPaths = "photo_paths"
        case identificationStatus = "identification_status"
        case identificationConfidence = "identification_confidence"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    var displayName: String {
        [brand, model].compactMap { $0 }.joined(separator: " ")
    }

    static func sampleDraft(ownerID: UUID) -> Watch {
        Watch(
            id: UUID(),
            userID: ownerID,
            brand: "Omega",
            model: "Speedmaster Professional",
            reference: "310.30.42.50.01.002",
            cost: 6200,
            monthBought: Date(),
            hasBox: true,
            hasPapers: true,
            condition: "excellent",
            personalNotes: "Stub identification until the Edge Function is wired.",
            photoPaths: [],
            identificationStatus: .identified,
            identificationConfidence: 0.91,
            createdAt: Date(),
            updatedAt: Date()
        )
    }
}
