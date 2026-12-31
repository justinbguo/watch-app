import Foundation

struct Watch: Identifiable, Codable, Hashable {
    var id: UUID
    var userID: UUID
    var brand: String?
    var model: String?
    var reference: String?
    var costCents: Int?
    var currencyCode: String
    var monthBought: Date?
    var hasBox: Bool?
    var hasPapers: Bool?
    var condition: String?
    var personalNotes: String?
    var photoPaths: [String]
    var artworkStyle: WatchArtworkStyle
    var identificationStatus: IdentificationStatus
    var identificationConfidence: Double?
    var createdAt: Date
    var updatedAt: Date
    /// Set on scanned watches. Older stores decode it as `nil`.
    var picture: WatchPicture? = nil
    /// Set on scanned watches, unless the person typed the value.
    var price: WatchPrice? = nil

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
        // Postgres stores numeric(12, 2) dollars; Swift keeps integer cents.
        case costCents = "cost"
        // Client-only until a currency column lands in a migration.
        case currencyCode = "currency_code"
        case monthBought = "month_bought"
        case hasBox = "has_box"
        case hasPapers = "has_papers"
        case condition
        case personalNotes = "personal_notes"
        case photoPaths = "photo_paths"
        // Client-only artwork used by local sample identification.
        case artworkStyle = "artwork_style"
        case identificationStatus = "identification_status"
        case identificationConfidence = "identification_confidence"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        // Client-only: the server has no column for the picture address.
        case picture
        // Client-only: the links behind an online price, and the scan that can fetch one.
        case price
    }

    var displayName: String {
        let name = [brand, model].compactMap { $0 }.joined(separator: " ")
        return name.isEmpty ? "Untitled watch" : name
    }

    static func sampleDraft(ownerID: UUID) -> Watch {
        Watch(
            id: UUID(),
            userID: ownerID,
            brand: "Omega",
            model: "Speedmaster Professional",
            reference: "310.30.42.50.01.001",
            costCents: 620_000,
            currencyCode: CurrencyMath.usd,
            monthBought: Date(),
            hasBox: true,
            hasPapers: true,
            condition: "excellent",
            personalNotes: "Placeholder identification until the Edge Function is wired.",
            photoPaths: [],
            artworkStyle: .speedmaster,
            identificationStatus: .identified,
            identificationConfidence: 0.91,
            createdAt: Date(),
            updatedAt: Date()
        )
    }
}

struct WatchDraft: Hashable {
    var brand: String
    var model: String
    var reference: String
    var costCents: Int?
    var identificationStatus: Watch.IdentificationStatus
    var identificationConfidence: Double?
    var artworkStyle: WatchArtworkStyle
    var photoPath: String?
    /// `nil` saves the watch with no value.
    var estimatedMarketValueCents: Int?
    var historicalSeries: [PricePoint]
    var hasBox: Bool? = nil
    var hasPapers: Bool? = nil
    var condition: String? = nil
    var personalNotes: String? = nil
    var monthBought: Date? = nil
    var picture: WatchPicture? = nil
    var price: WatchPrice? = nil
}

enum WatchCondition {
    static let standard = ["Unworn", "Excellent", "Good", "Fair"]

    /// Excellent is the market baseline. Unknown text leaves the price unchanged.
    static func multiplier(for condition: String?) -> Double {
        switch condition?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "unworn": 1.08
        case "excellent": 1
        case "good": 0.92
        case "fair": 0.82
        default: 1
        }
    }

    static func boxPapersMultiplier(hasBox: Bool?, hasPapers: Bool?) -> Double {
        switch (hasBox == true, hasPapers == true) {
        case (true, true): 1.08
        case (false, true): 1.04
        case (true, false): 1.03
        default: 1
        }
    }

    static func applyOwnerMultipliers(
        cents: Int,
        condition: String?,
        hasBox: Bool?,
        hasPapers: Bool?
    ) -> Int {
        Int((Double(cents) * multiplier(for: condition) * boxPapersMultiplier(hasBox: hasBox, hasPapers: hasPapers)).rounded())
    }

    /// Conditions were free text, so a saved value outside the standard list keeps its own choice.
    static func options(including saved: String?) -> [String] {
        let saved = saved?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !saved.isEmpty, !standard.contains(where: { matches($0, saved) }) else { return standard }
        return [saved] + standard
    }

    static func matches(_ option: String, _ value: String) -> Bool {
        option.caseInsensitiveCompare(value.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
    }
}
