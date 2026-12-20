import Foundation

struct SampleWatchReference: Identifiable, Hashable {
    var id: String
    var brand: String
    var model: String
    var referenceNumber: String
    var estimatedMarketValueCents: Int
    var artworkStyle: WatchArtworkStyle
    var sampleConfidence: Double
    var photoConfidence: Double

    var displayName: String { "\(brand) \(model)" }

    func identification(confidence: Double, now: Date = Date()) -> WatchIdentificationResult {
        WatchIdentificationResult(
            brand: brand,
            model: model,
            referenceNumber: referenceNumber,
            estimatedMarketValueCents: estimatedMarketValueCents,
            currencyCode: CurrencyMath.usd,
            confidence: confidence,
            historicalSeries: SampleWatchCatalog.twelveMonthSeries(
                endingAt: estimatedMarketValueCents,
                seed: id,
                now: now
            ),
            artworkStyle: artworkStyle,
            catalogID: id
        )
    }
}

enum SampleWatchCatalog {
    static let rolexSubmariner = SampleWatchReference(
        id: "rolex-submariner-124060",
        brand: "Rolex",
        model: "Submariner",
        referenceNumber: "124060",
        estimatedMarketValueCents: 1_085_000,
        artworkStyle: .submariner,
        sampleConfidence: 0.96,
        photoConfidence: 0.84
    )

    static let omegaSpeedmaster = SampleWatchReference(
        id: "omega-speedmaster-professional",
        brand: "Omega",
        model: "Speedmaster Professional",
        referenceNumber: "310.30.42.50.01.001",
        estimatedMarketValueCents: 640_000,
        artworkStyle: .speedmaster,
        sampleConfidence: 0.94,
        photoConfidence: 0.82
    )

    static let tudorBlackBay58 = SampleWatchReference(
        id: "tudor-black-bay-58",
        brand: "Tudor",
        model: "Black Bay 58",
        referenceNumber: "M79030N-0001",
        estimatedMarketValueCents: 365_000,
        artworkStyle: .blackBay,
        sampleConfidence: 0.93,
        photoConfidence: 0.80
    )

    static let cartierSantos = SampleWatchReference(
        id: "cartier-santos-medium",
        brand: "Cartier",
        model: "Santos Medium",
        referenceNumber: "WSSA0029",
        estimatedMarketValueCents: 720_000,
        artworkStyle: .santos,
        sampleConfidence: 0.92,
        photoConfidence: 0.79
    )

    static let seikoSKX = SampleWatchReference(
        id: "seiko-skx007",
        brand: "Seiko",
        model: "SKX007",
        referenceNumber: "SKX007K2",
        estimatedMarketValueCents: 28_000,
        artworkStyle: .skx,
        sampleConfidence: 0.90,
        photoConfidence: 0.76
    )

    static let grandSeikoSnowflake = SampleWatchReference(
        id: "grand-seiko-snowflake",
        brand: "Grand Seiko",
        model: "Snowflake",
        referenceNumber: "SBGA211",
        estimatedMarketValueCents: 580_000,
        artworkStyle: .generic,
        sampleConfidence: 0.91,
        photoConfidence: 0.78
    )

    static let all: [SampleWatchReference] = [
        rolexSubmariner,
        omegaSpeedmaster,
        tudorBlackBay58,
        cartierSantos,
        seikoSKX,
        grandSeikoSnowflake
    ]

    /// Four tappable cards shown during onboarding and add-watch.
    static let onboardingSamples: [SampleWatchReference] = [
        rolexSubmariner,
        omegaSpeedmaster,
        tudorBlackBay58,
        cartierSantos
    ]

    static func reference(id: String) -> SampleWatchReference? {
        all.first { $0.id == id }
    }

    static func twelveMonthSeries(endingAt valueCents: Int, seed: String, now: Date = Date()) -> [PricePoint] {
        let calendar = Calendar(identifier: .gregorian)
        let seedValue = seed.utf8.reduce(0) { ($0 &* 33) &+ Int($1) }
        return (0..<13).map { offset in
            let monthsAgo = 12 - offset
            let date = calendar.date(byAdding: .month, value: -monthsAgo, to: now) ?? now
            let wave = ((seedValue &+ offset * 17) % 9) - 4
            let drift = (offset - 6) * 180
            let point = max(1_000, valueCents + (wave * 1_250) + drift)
            let resolved = offset == 12 ? valueCents : point
            return PricePoint(date: date, valueCents: resolved)
        }
    }
}
