import Foundation

struct PricePoint: Codable, Hashable, Identifiable {
    var id: Date { date }
    var date: Date
    var valueCents: Int

    enum CodingKeys: String, CodingKey {
        case date
        case valueCents = "value_cents"
    }
}

struct WatchIdentificationResult: Codable, Hashable {
    var brand: String
    var model: String
    var referenceNumber: String
    /// `nil` when no price is known. Never show that as $0.
    var estimatedMarketValueCents: Int?
    var currencyCode: String
    var confidence: Double
    var historicalSeries: [PricePoint]
    var artworkStyle: WatchArtworkStyle
    var catalogID: String?
    /// Set when the answer came from a photo.
    var scan: ScanDetails? = nil

    /// Empty and editable, for a watch the person types in.
    static let manual = WatchIdentificationResult(
        brand: "",
        model: "",
        referenceNumber: "",
        estimatedMarketValueCents: nil,
        currencyCode: CurrencyMath.usd,
        confidence: 0,
        historicalSeries: [],
        artworkStyle: .generic,
        catalogID: nil
    )

    var displayName: String {
        "\(brand) \(model)"
    }
}
