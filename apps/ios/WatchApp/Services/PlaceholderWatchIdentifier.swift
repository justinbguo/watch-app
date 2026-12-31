import Foundation

/// Catalog facts for a watch the person picked by name. A photo never comes here.
enum PlaceholderWatchIdentifier {
    static func identify(sampleID: String, now: Date = Date()) -> WatchIdentificationResult {
        guard let reference = WatchCatalog.reference(id: sampleID) else { return .manual }
        return reference.identification(confidence: reference.sampleConfidence, now: now)
    }
}
