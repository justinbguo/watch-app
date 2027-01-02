import Foundation

/// Placeholder price moves per maker, in tenths of a percent.
/// Replace with a licensed price source before release, together with `OnboardingCopy.brandNote`.
struct BrandInsight: Equatable {
    var oneYearTenths: Int
    var fiveYearTenths: Int

    static func of(_ brand: WatchmakerBrand) -> BrandInsight {
        placeholders[WatchCatalog.catalogBrandName(for: brand)] ?? BrandInsight(oneYearTenths: 21, fiveYearTenths: 124)
    }

    private static let placeholders: [String: BrandInsight] = [
        "Rolex": .init(oneYearTenths: 64, fiveYearTenths: 382),
        "Omega": .init(oneYearTenths: 38, fiveYearTenths: 215),
        "Patek Philippe": .init(oneYearTenths: 72, fiveYearTenths: 446),
        "Audemars Piguet": .init(oneYearTenths: 57, fiveYearTenths: 401),
        "Cartier": .init(oneYearTenths: 81, fiveYearTenths: 338),
        "Tudor": .init(oneYearTenths: 29, fiveYearTenths: 162),
        "Seiko": .init(oneYearTenths: 24, fiveYearTenths: 143),
        "Grand Seiko": .init(oneYearTenths: 33, fiveYearTenths: 187),
        "Jaeger-LeCoultre": .init(oneYearTenths: 41, fiveYearTenths: 176),
        "IWC": .init(oneYearTenths: 18, fiveYearTenths: 98),
        "Breitling": .init(oneYearTenths: 15, fiveYearTenths: 87),
        "Panerai": .init(oneYearTenths: -12, fiveYearTenths: 54),
        "TAG Heuer": .init(oneYearTenths: 12, fiveYearTenths: 76),
        "Casio": .init(oneYearTenths: 9, fiveYearTenths: 61)
    ]
}

extension WatchmakerBrand {
    /// Catalog watches with their own render, best known first.
    var renderedWatches: [SampleWatchReference] {
        let name = WatchCatalog.catalogBrandName(for: self)
        return WatchCatalog.renderedReferences.filter { $0.brand == name }
    }

    var averagePriceCents: Int {
        let prices = catalogWatches.compactMap(\.estimatedMarketValueCents)
        guard !prices.isEmpty else { return 0 }
        return prices.reduce(0, +) / prices.count / 10_000 * 10_000
    }
}
