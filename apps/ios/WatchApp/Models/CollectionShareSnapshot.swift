import Foundation
import SwiftUI

/// Studio colorway for the 9:16 Collection Story Poster.
enum CollectionShareColorway: String, CaseIterable, Identifiable, Hashable {
    case obsidian
    case emerald
    case espresso
    case navy
    case ivory

    var id: String { rawValue }

    var accessibilityID: String { "collection-share-swatch-\(rawValue)" }

    var accessibilityLabel: String {
        switch self {
        case .obsidian: return "Black"
        case .emerald: return "Emerald"
        case .espresso: return "Espresso"
        case .navy: return "Navy"
        case .ivory: return "Ivory"
        }
    }

    var isLight: Bool { self == .ivory }

    var ink: Color {
        isLight ? AppTheme.SharePoster.ivoryInk : Color.white
    }

    var mutedInk: Color {
        ink.opacity(isLight ? 0.58 : 0.62)
    }

    var hairline: Color {
        isLight ? Color.black.opacity(0.08) : Color.white.opacity(0.08)
    }

    var swatchFill: Color {
        switch self {
        case .obsidian: return AppTheme.SharePoster.hex(AppTheme.SharePoster.obsidianTopHex)
        case .emerald: return AppTheme.SharePoster.hex(AppTheme.SharePoster.emeraldTopHex)
        case .espresso: return AppTheme.SharePoster.hex(AppTheme.SharePoster.espressoTopHex)
        case .navy: return AppTheme.SharePoster.hex(AppTheme.SharePoster.navyTopHex)
        case .ivory: return AppTheme.SharePoster.hex(AppTheme.SharePoster.ivoryTopHex)
        }
    }

    var studioTop: Color {
        switch self {
        case .obsidian: return AppTheme.SharePoster.hex(AppTheme.SharePoster.obsidianTopHex)
        case .emerald: return AppTheme.SharePoster.hex(AppTheme.SharePoster.emeraldTopHex)
        case .espresso: return AppTheme.SharePoster.hex(AppTheme.SharePoster.espressoTopHex)
        case .navy: return AppTheme.SharePoster.hex(AppTheme.SharePoster.navyTopHex)
        case .ivory: return AppTheme.SharePoster.hex(AppTheme.SharePoster.ivoryTopHex)
        }
    }

    var studioMid: Color {
        switch self {
        case .obsidian: return AppTheme.SharePoster.hex(AppTheme.SharePoster.obsidianBottomHex)
        case .emerald: return AppTheme.SharePoster.hex(AppTheme.SharePoster.emeraldMidHex)
        case .espresso: return AppTheme.SharePoster.hex(AppTheme.SharePoster.espressoMidHex)
        case .navy: return AppTheme.SharePoster.hex(AppTheme.SharePoster.navyMidHex)
        case .ivory: return AppTheme.SharePoster.hex(AppTheme.SharePoster.ivoryMidHex)
        }
    }

    var studioBottom: Color {
        switch self {
        case .obsidian: return AppTheme.SharePoster.hex(AppTheme.SharePoster.obsidianBottomHex)
        case .emerald: return AppTheme.SharePoster.hex(AppTheme.SharePoster.emeraldBottomHex)
        case .espresso: return AppTheme.SharePoster.hex(AppTheme.SharePoster.espressoBottomHex)
        case .navy: return AppTheme.SharePoster.hex(AppTheme.SharePoster.navyBottomHex)
        case .ivory: return AppTheme.SharePoster.hex(AppTheme.SharePoster.ivoryBottomHex)
        }
    }

    var spotlightCore: Color {
        switch self {
        case .obsidian:
            return Color.white.opacity(0.13)
        case .emerald:
            return AppTheme.SharePoster.hex(0x1F6A4A, opacity: 0.55)
        case .espresso:
            return AppTheme.SharePoster.hex(0xC4A07A, opacity: 0.22)
        case .navy:
            return AppTheme.SharePoster.hex(0x8FB4E8, opacity: 0.20)
        case .ivory:
            return Color.white.opacity(0.72)
        }
    }

    var spotlightMid: Color {
        switch self {
        case .obsidian:
            return AppTheme.SharePoster.hex(AppTheme.SharePoster.obsidianSpotMidHex, opacity: 0.05)
        case .emerald:
            return AppTheme.SharePoster.hex(AppTheme.SharePoster.emeraldTopHex, opacity: 0.28)
        case .espresso:
            return AppTheme.SharePoster.hex(AppTheme.SharePoster.espressoTopHex, opacity: 0.18)
        case .navy:
            return AppTheme.SharePoster.hex(AppTheme.SharePoster.navyTopHex, opacity: 0.22)
        case .ivory:
            return AppTheme.SharePoster.hex(AppTheme.SharePoster.ivoryMidHex, opacity: 0.35)
        }
    }
}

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
    var colorway: CollectionShareColorway = .obsidian
    var capturedAt: Date = Date()

    var watchCount: Int { watches.count }

    var watchCountLabel: String {
        watchCount == 1 ? "1 watch" : "\(watchCount) watches"
    }

    var monthYearLabel: String {
        CollectionShareSnapshot.monthYearFormatter.string(from: capturedAt)
    }

    private static let monthYearFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM yyyy"
        return formatter
    }()

    static func make(
        watches: [Watch],
        valuations: [WatchValuation],
        hidesValues: Bool,
        colorway: CollectionShareColorway = .obsidian,
        capturedAt: Date = Date(),
        selectedIDs: [UUID]? = nil
    ) -> CollectionShareSnapshot {
        let source: [Watch]
        if let selectedIDs {
            let lookup = Dictionary(uniqueKeysWithValues: watches.map { ($0.id, $0) })
            source = selectedIDs.compactMap { lookup[$0] }
        } else {
            source = Array(watches.prefix(AppTheme.Layout.collectionShareMaxWatches))
        }
        let items = source.map { watch in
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
            hidesValues: hidesValues,
            colorway: colorway,
            capturedAt: capturedAt
        )
    }

    static func make(
        samples: [SampleWatchReference],
        hidesValues: Bool,
        colorway: CollectionShareColorway = .obsidian,
        capturedAt: Date = Date()
    ) -> CollectionShareSnapshot {
        let items = samples.prefix(AppTheme.Layout.collectionShareMaxWatches).map { sample in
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
            watches: Array(items),
            totalValueCents: items.reduce(0) { $0 + $1.valueCents },
            hidesValues: hidesValues,
            colorway: colorway,
            capturedAt: capturedAt
        )
    }
}

/// Hero-cluster sizing for the Story Poster watch stage.
enum CollectionSharePosterLayout {
    static func centerArtwork(for watchCount: Int, canvasWidth: CGFloat) -> CGFloat {
        let scale = canvasWidth / AppTheme.Layout.collectionShareCardWidth
        let base: CGFloat
        switch watchCount {
        case 0, 1:
            base = AppTheme.Layout.collectionShareHeroArtwork
        case 2:
            base = AppTheme.Layout.collectionSharePairArtwork
        case 3:
            base = AppTheme.Layout.collectionShareTrioArtwork
        case 4:
            base = 156
        case 5:
            base = 138
        default:
            base = AppTheme.Layout.collectionShareGridArtwork
        }
        return base * scale
    }

    static func flankArtwork(for watchCount: Int, canvasWidth: CGFloat) -> CGFloat {
        centerArtwork(for: watchCount, canvasWidth: canvasWidth) * AppTheme.Layout.collectionShareFlankScale
    }

    static func overlap(for watchCount: Int, canvasWidth: CGFloat) -> CGFloat {
        let flank = flankArtwork(for: watchCount, canvasWidth: canvasWidth)
        switch watchCount {
        case 0, 1:
            return 0
        case 2:
            return flank * 0.28
        case 3:
            return flank * 0.34
        default:
            return flank * 0.38
        }
    }
}

/// Balanced column counts kept for older share-grid tests.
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
