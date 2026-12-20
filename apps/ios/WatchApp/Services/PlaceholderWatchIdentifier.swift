import CryptoKit
import Foundation

enum PlaceholderWatchIdentifier {
    static func identify(sampleID: String?, photoData: Data?, now: Date = Date()) -> WatchIdentificationResult {
        if let sampleID, let reference = SampleWatchCatalog.reference(id: sampleID) {
            return reference.identification(confidence: reference.sampleConfidence, now: now)
        }

        if let photoData, !photoData.isEmpty {
            let digest = SHA256.hash(data: photoData)
            let bytes = Array(digest)
            let index = Int(bytes[0]) % SampleWatchCatalog.all.count
            let reference = SampleWatchCatalog.all[index]
            return reference.identification(confidence: reference.photoConfidence, now: now)
        }

        return WatchIdentificationResult(
            brand: "",
            model: "",
            referenceNumber: "",
            estimatedMarketValueCents: 0,
            currencyCode: CurrencyMath.usd,
            confidence: 0,
            historicalSeries: [],
            artworkStyle: .generic,
            catalogID: nil
        )
    }
}
