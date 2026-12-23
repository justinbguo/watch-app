import Foundation
import SwiftUI
import UIKit

/// One watch on a shareable Collection poster.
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

/// Curated studio backdrops for the share poster.
enum SharePosterBackground: String, CaseIterable, Identifiable, Hashable {
    case obsidian
    case deepForest
    case warmCharcoal
    case midnightNavy
    case champagneIvory

    var id: String { rawValue }

    var title: String {
        switch self {
        case .obsidian: return "Black"
        case .deepForest: return "Deep Forest"
        case .warmCharcoal: return "Warm Charcoal"
        case .midnightNavy: return "Midnight Navy"
        case .champagneIvory: return "Champagne Ivory"
        }
    }

    var accessibilityID: String {
        "collection-share-theme-\(rawValue)"
    }

    var canvasHex: UInt32 {
        switch self {
        case .obsidian: return 0x090A0A
        case .deepForest: return 0x0D2B20
        case .warmCharcoal: return 0x2B2119
        case .midnightNavy: return 0x13223A
        case .champagneIvory: return 0xFAF8F4
        }
    }

    var midHex: UInt32 {
        switch self {
        case .obsidian: return 0x090A0A
        case .deepForest: return 0x081C15
        case .warmCharcoal: return 0x140F0C
        case .midnightNavy: return 0x0A1221
        case .champagneIvory: return 0xEFECE4
        }
    }

    var bottomHex: UInt32 {
        switch self {
        case .obsidian: return 0x090A0A
        case .deepForest: return 0x040F0B
        case .warmCharcoal: return 0x090706
        case .midnightNavy: return 0x050912
        case .champagneIvory: return 0xE5E0D5
        }
    }

    var highlightHex: UInt32 {
        switch self {
        case .obsidian: return 0x242827
        case .deepForest: return 0x1F6A4A
        case .warmCharcoal: return 0xC4A07A
        case .midnightNavy: return 0x8FB4E8
        case .champagneIvory: return 0xFFFFFF
        }
    }

    var inkHex: UInt32 {
        self == .champagneIvory ? 0x111312 : 0xF4F7F5
    }

    var mutedHex: UInt32 {
        self == .champagneIvory ? 0x5C615E : 0xC5CDC8
    }

    var swatchHex: UInt32 { canvasHex }

    var canvas: Color { Color(uiColor: UIColor(hex: canvasHex)) }
    var mid: Color { Color(uiColor: UIColor(hex: midHex)) }
    var bottom: Color { Color(uiColor: UIColor(hex: bottomHex)) }
    var highlight: Color { Color(uiColor: UIColor(hex: highlightHex)) }
    var ink: Color { Color(uiColor: UIColor(hex: inkHex)) }
    var muted: Color { Color(uiColor: UIColor(hex: mutedHex)) }
    var swatch: Color { Color(uiColor: UIColor(hex: swatchHex)) }
    var usesDarkInk: Bool { self == .champagneIvory }
    var hairline: Color { usesDarkInk ? Color.black.opacity(0.08) : Color.white.opacity(0.08) }

    var spotlightCore: Color {
        switch self {
        case .obsidian: return highlight
        case .deepForest: return highlight.opacity(0.55)
        case .warmCharcoal: return highlight.opacity(0.22)
        case .midnightNavy: return highlight.opacity(0.20)
        case .champagneIvory: return Color.white.opacity(0.72)
        }
    }

    var spotlightMid: Color {
        switch self {
        case .obsidian: return Color(uiColor: UIColor(hex: 0x161918, alpha: 0.92))
        case .deepForest: return canvas.opacity(0.28)
        case .warmCharcoal: return canvas.opacity(0.18)
        case .midnightNavy: return canvas.opacity(0.22)
        case .champagneIvory: return mid.opacity(0.35)
        }
    }
}

/// Pre-share editor state: featured watches, order, backdrop, and hide-values.
struct SharePosterConfig: Hashable {
    static let maxWatches = 6

    var orderedIDs: [UUID]
    var featuredIDs: Set<UUID>
    var background: SharePosterBackground
    var hidesValues: Bool

    var featuredCount: Int { featuredOrderedIDs.count }

    var featuredOrderedIDs: [UUID] {
        orderedIDs.filter { featuredIDs.contains($0) }
    }

    var selectionLabel: String {
        "\(featuredCount) / \(Self.maxWatches) selected"
    }

    static func make(
        watches: [CollectionShareWatch],
        hidesValues: Bool = false,
        background: SharePosterBackground = .obsidian
    ) -> SharePosterConfig {
        let ids = watches.map(\.id)
        return SharePosterConfig(
            orderedIDs: ids,
            featuredIDs: Set(ids.prefix(maxWatches)),
            background: background,
            hidesValues: hidesValues
        )
    }

    func isFeatured(_ id: UUID) -> Bool {
        featuredIDs.contains(id)
    }

    func canFeature(_ id: UUID) -> Bool {
        featuredIDs.contains(id) || featuredIDs.count < Self.maxWatches
    }

    mutating func toggleFeatured(_ id: UUID) {
        if featuredIDs.contains(id) {
            featuredIDs.remove(id)
        } else if featuredIDs.count < Self.maxWatches {
            featuredIDs.insert(id)
        }
    }

    mutating func move(from offsets: IndexSet, to destination: Int) {
        orderedIDs.move(fromOffsets: offsets, toOffset: destination)
    }

    mutating func moveUp(_ id: UUID) {
        guard let index = orderedIDs.firstIndex(of: id), index > 0 else { return }
        orderedIDs.swapAt(index, index - 1)
    }

    mutating func moveDown(_ id: UUID) {
        guard let index = orderedIDs.firstIndex(of: id), index < orderedIDs.count - 1 else { return }
        orderedIDs.swapAt(index, index + 1)
    }

    func featuredWatches(from watches: [CollectionShareWatch]) -> [CollectionShareWatch] {
        let lookup = Dictionary(uniqueKeysWithValues: watches.map { ($0.id, $0) })
        return featuredOrderedIDs.compactMap { lookup[$0] }
    }

    func orderedWatches(from watches: [CollectionShareWatch]) -> [CollectionShareWatch] {
        let lookup = Dictionary(uniqueKeysWithValues: watches.map { ($0.id, $0) })
        return orderedIDs.compactMap { lookup[$0] }
    }
}

/// Value snapshot used by the share poster and `CollectionShareRenderer`.
struct CollectionShareSnapshot: Hashable {
    var watches: [CollectionShareWatch]
    var collectionWatchCount: Int
    var totalValueCents: Int
    var hidesValues: Bool
    var background: SharePosterBackground
    var stamp: String

    var watchCount: Int { watches.count }

    var hiddenWatchCount: Int {
        max(0, collectionWatchCount - watchCount)
    }

    var watchCountLabel: String {
        watchCount == 1 ? "1 watch" : "\(watchCount) watches"
    }

    var moreLabel: String? {
        hiddenWatchCount > 0 ? "+\(hiddenWatchCount) more" : nil
    }

    static func watches(
        from watches: [Watch],
        valuations: [WatchValuation]
    ) -> [CollectionShareWatch] {
        watches.map { watch in
            CollectionShareWatch(
                id: watch.id,
                brand: watch.brand,
                model: watch.model,
                reference: watch.reference,
                artworkStyle: watch.artworkStyle,
                valueCents: PortfolioAggregator.latestValuation(for: watch.id, in: valuations)?.estimatedValueCents ?? 0
            )
        }
    }

    static func make(
        watches: [Watch],
        valuations: [WatchValuation],
        hidesValues: Bool,
        config: SharePosterConfig? = nil,
        now: Date = Date()
    ) -> CollectionShareSnapshot {
        make(
            items: Self.watches(from: watches, valuations: valuations),
            hidesValues: hidesValues,
            config: config,
            now: now
        )
    }

    static func make(
        samples: [SampleWatchReference],
        hidesValues: Bool,
        config: SharePosterConfig? = nil,
        now: Date = Date()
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
        return make(items: items, hidesValues: hidesValues, config: config, now: now)
    }

    static func stampLabel(for date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM yyyy"
        return formatter.string(from: date)
    }

    private static func make(
        items: [CollectionShareWatch],
        hidesValues: Bool,
        config: SharePosterConfig?,
        now: Date
    ) -> CollectionShareSnapshot {
        let resolved = config ?? SharePosterConfig.make(watches: items, hidesValues: hidesValues)
        let featured = resolved.featuredWatches(from: items)
        return CollectionShareSnapshot(
            watches: featured,
            collectionWatchCount: items.count,
            totalValueCents: featured.reduce(0) { $0 + $1.valueCents },
            hidesValues: resolved.hidesValues,
            background: resolved.background,
            stamp: stampLabel(for: now)
        )
    }
}

/// Width math for the 9:16 Story Poster. The card width is locked first so the
/// hero cluster cannot push list rows off the left edge.
enum CollectionSharePosterLayout {
    static let horizontalPadding: CGFloat = AppTheme.Layout.collectionSharePosterPadding

    static func contentWidth(cardWidth: CGFloat, scale: CGFloat = 1) -> CGFloat {
        max(0, cardWidth - (horizontalPadding * scale * 2))
    }

    static func fanClusterWidth(watchCount: Int, scale: CGFloat = 1) -> CGFloat {
        let center = (watchCount == 2
            ? AppTheme.Layout.collectionSharePairArtwork
            : AppTheme.Layout.collectionShareTrioArtwork) * scale
        let flank = center * AppTheme.Layout.collectionShareFlankScale
        let overlap = flank * (watchCount == 2 ? 0.28 : 0.34)
        if watchCount <= 1 {
            return AppTheme.Layout.collectionShareHeroArtwork * scale
        }
        if watchCount == 2 {
            return flank + center - overlap
        }
        return flank + center + flank - (overlap * 2)
    }

    static func fanFitScale(watchCount: Int, cardWidth: CGFloat, scale: CGFloat = 1) -> CGFloat {
        let raw = fanClusterWidth(watchCount: watchCount, scale: scale)
        let available = contentWidth(cardWidth: cardWidth, scale: scale)
        guard raw > 0 else { return 1 }
        return min(1, available / raw)
    }
}

/// Hero composition for the share poster. Caps at `SharePosterConfig.maxWatches`.
enum CollectionShareGrid {
    static func columnCount(for watchCount: Int) -> Int {
        switch watchCount {
        case 0, 1:
            return 1
        case 2, 4:
            return 2
        case 5, 6:
            return 3
        default:
            return min(3, max(1, watchCount))
        }
    }

    static func usesFan(for watchCount: Int) -> Bool {
        (2...3).contains(watchCount)
    }

    static func usesTwoRowShowcase(for watchCount: Int) -> Bool {
        (4...SharePosterConfig.maxWatches).contains(watchCount)
    }
}
