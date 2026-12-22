import Foundation

/// One watch on a shareable Collection card.
struct CollectionShareWatch: Identifiable, Hashable {
    var id: UUID
    var brand: String?
    var model: String?
    var reference: String?
    var artworkStyle: WatchArtworkStyle
    var valueCents: Int

    var displayTitle: String {
        WatchNameFormatting.displayTitle(brand: brand, model: model)
    }

    var conciseTitle: String {
        WatchNameFormatting.displayModel(brand: brand, model: model)
    }
}

/// Value snapshot used by the share pop-up and `CollectionShareRenderer`.
struct CollectionShareSnapshot: Hashable {
    var watches: [CollectionShareWatch]
    var totalValueCents: Int
    var hidesValues: Bool

    var watchCount: Int { watches.count }

    var watchCountLabel: String {
        watchCount == 1 ? "1 watch" : "\(watchCount) watches"
    }

    static func make(
        watches: [Watch],
        valuations: [WatchValuation],
        hidesValues: Bool
    ) -> CollectionShareSnapshot {
        let items = watches.map { watch in
            CollectionShareWatch(
                id: watch.id,
                brand: watch.brand,
                model: watch.model,
                reference: watch.reference,
                artworkStyle: watch.artworkStyle,
                valueCents: PortfolioAggregator.latestValuation(for: watch.id, in: valuations)?.estimatedValueCents ?? 0
            )
        }
        let total = items.reduce(0) { $0 + $1.valueCents }
        return CollectionShareSnapshot(
            watches: items,
            totalValueCents: total,
            hidesValues: hidesValues
        )
    }

    static func make(
        samples: [SampleWatchReference],
        hidesValues: Bool
    ) -> CollectionShareSnapshot {
        let items = samples.map { sample in
            CollectionShareWatch(
                id: UUID(),
                brand: sample.brand,
                model: sample.model,
                reference: sample.referenceNumber,
                artworkStyle: sample.artworkStyle,
                valueCents: sample.estimatedMarketValueCents
            )
        }
        return CollectionShareSnapshot(
            watches: items,
            totalValueCents: items.reduce(0) { $0 + $1.valueCents },
            hidesValues: hidesValues
        )
    }
}

/// Balanced column counts for the share card grid.
enum CollectionShareGrid {
    static func columnCount(for watchCount: Int) -> Int {
        switch watchCount {
        case 0, 1:
            return 1
        case 2, 4:
            return 2
        default:
            return 3
        }
    }
}
