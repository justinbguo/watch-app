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
    var estimatedMarketValueCents: Int
    var currencyCode: String
    var confidence: Double
    var historicalSeries: [PricePoint]
    var artworkStyle: WatchArtworkStyle
    var catalogID: String?

    var displayName: String {
        "\(brand) \(model)"
    }

    func applyingManualOverride(
        brand: String,
        model: String,
        referenceNumber: String,
        estimatedMarketValueCents: Int
    ) -> WatchIdentificationResult {
        var copy = self
        copy.brand = brand
        copy.model = model
        copy.referenceNumber = referenceNumber
        copy.estimatedMarketValueCents = estimatedMarketValueCents
        if brand != self.brand || model != self.model || referenceNumber != self.referenceNumber {
            copy.confidence = min(copy.confidence, 0.55)
        }
        return copy
    }
}
