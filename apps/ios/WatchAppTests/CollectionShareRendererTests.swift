import SwiftUI
import UIKit
import XCTest
@testable import WatchApp

@MainActor
final class CollectionShareRendererTests: XCTestCase {
    func testShareRendererProducesNonEmptyImagesWithValuesShown() {
        assertRenderedImages(hidesValues: false)
    }

    func testShareRendererProducesNonEmptyImagesWithValuesHidden() {
        assertRenderedImages(hidesValues: true)
    }

    func testShareGridBalancesOneThreeAndSixWatches() {
        XCTAssertEqual(CollectionShareGrid.columnCount(for: 0), 1)
        XCTAssertEqual(CollectionShareGrid.columnCount(for: 1), 1)
        XCTAssertTrue(CollectionShareGrid.usesFan(for: 3))
        XCTAssertTrue(CollectionShareGrid.usesTwoRowShowcase(for: 6))
        XCTAssertEqual(CollectionShareGrid.columnCount(for: 6), 3)
        XCTAssertEqual(AppTheme.Layout.collectionShareHeroArtwork, 220)
        XCTAssertGreaterThan(
            AppTheme.Layout.collectionShareHeroArtwork,
            AppTheme.Layout.collectionShareTrioArtwork
        )
        XCTAssertEqual(AppTheme.Layout.collectionShareTrioArtwork, 202)
        XCTAssertEqual(
            CollectionShareSnapshot.make(samples: Array(SampleWatchCatalog.all.prefix(1)), hidesValues: false).watchCountLabel,
            "1 watch"
        )
        XCTAssertEqual(
            CollectionShareSnapshot.make(samples: Array(SampleWatchCatalog.all.prefix(3)), hidesValues: true).watchCountLabel,
            "3 watches"
        )
        XCTAssertEqual(SharePosterConfig.maxWatches, 6)
        XCTAssertEqual(AppTheme.Layout.sharePosterMaxWatches, 6)
    }

    func testSharePosterLocksInnerWidthAndSymmetricInsets() {
        let cardWidth = AppTheme.Layout.collectionShareCardWidth
        let contentWidth = CollectionSharePosterLayout.contentWidth(cardWidth: cardWidth)
        XCTAssertEqual(AppTheme.Layout.collectionSharePosterRadius, 28)
        XCTAssertEqual(AppTheme.Layout.collectionSharePosterPadding, 22)
        XCTAssertEqual(contentWidth, cardWidth - 44, accuracy: 0.1)
        XCTAssertEqual(
            CollectionSharePosterLayout.horizontalPadding,
            AppTheme.Layout.collectionSharePosterPadding
        )

        let rawTrio = CollectionSharePosterLayout.fanClusterWidth(watchCount: 3)
        XCTAssertGreaterThan(rawTrio, contentWidth, "Unfitted 3-watch cluster must not be allowed to widen the card")
        let fit = CollectionSharePosterLayout.fanFitScale(watchCount: 3, cardWidth: cardWidth)
        XCTAssertLessThan(fit, 1)
        XCTAssertEqual(rawTrio * fit, contentWidth, accuracy: 0.5)

        let snapshot = CollectionShareSnapshot.make(
            samples: Array(SampleWatchCatalog.demoCollectionReferences),
            hidesValues: false
        )
        let image = CollectionShareRenderer.render(snapshot, colorScheme: .dark)
        XCTAssertNotNil(image)
        XCTAssertEqual(image?.size.width ?? 0, cardWidth, accuracy: 0.5)

        guard let cgImage = image?.cgImage else {
            return XCTFail("Rendered poster missing CGImage")
        }
        let insets = brightContentInsets(in: cgImage, startYFraction: 0.58)
        XCTAssertGreaterThanOrEqual(insets.left, 16, "Left list inset clipped: \(insets.left)")
        XCTAssertGreaterThanOrEqual(insets.right, 16, "Right list inset clipped: \(insets.right)")
        XCTAssertEqual(insets.left, insets.right, accuracy: 10, "Poster list insets are asymmetric")
    }

    func testShareRendererHandlesEmptyCollection() {
        let snapshot = CollectionShareSnapshot(
            watches: [],
            collectionWatchCount: 0,
            totalValueCents: 0,
            hidesValues: false,
            background: .obsidian,
            stamp: "Dec 2026"
        )
        let image = CollectionShareRenderer.render(snapshot, colorScheme: .light)
        XCTAssertNotNil(image)
        XCTAssertGreaterThan(image?.size.width ?? 0, 0)
        XCTAssertGreaterThan(image?.pngData()?.count ?? 0, 0)
    }

    func testSharePosterCapsFeaturedWatchesAtSix() {
        let watches = sampleWatches(count: 8)
        let config = SharePosterConfig.make(watches: watches)
        XCTAssertEqual(config.featuredCount, 6)
        XCTAssertEqual(config.featuredWatches(from: watches).count, 6)
        XCTAssertEqual(config.selectionLabel, "6 / 6 selected")

        let snapshot = CollectionShareSnapshot.make(samples: Array(SampleWatchCatalog.all.prefix(8)), hidesValues: false)
        XCTAssertEqual(snapshot.watchCount, 6)
        XCTAssertEqual(snapshot.collectionWatchCount, 8)
        XCTAssertEqual(snapshot.moreLabel, "+2 more")
        XCTAssertEqual(snapshot.watchCountLabel, "6 watches")
    }

    func testSharePosterRejectsASeventhFeaturedWatch() {
        var watches = sampleWatches(count: 8)
        var config = SharePosterConfig.make(watches: watches)
        let seventh = watches[6].id
        XCTAssertFalse(config.canFeature(seventh))
        config.toggleFeatured(seventh)
        XCTAssertEqual(config.featuredCount, 6)
        XCTAssertFalse(config.isFeatured(seventh))

        config.toggleFeatured(watches[0].id)
        XCTAssertEqual(config.featuredCount, 5)
        XCTAssertTrue(config.canFeature(seventh))
        config.toggleFeatured(seventh)
        XCTAssertEqual(config.featuredCount, 6)
        XCTAssertTrue(config.isFeatured(seventh))
        XCTAssertFalse(config.isFeatured(watches[0].id))
        _ = watches
    }

    func testSharePosterReordersFeaturedWatches() {
        let watches = sampleWatches(count: 4)
        var config = SharePosterConfig.make(watches: watches)
        XCTAssertEqual(config.featuredWatches(from: watches).map(\.id), watches.map(\.id))

        config.moveDown(watches[0].id)
        XCTAssertEqual(config.orderedIDs.first, watches[1].id)
        XCTAssertEqual(config.featuredWatches(from: watches).first?.id, watches[1].id)

        config.moveUp(watches[0].id)
        XCTAssertEqual(config.featuredWatches(from: watches).map(\.id), watches.map(\.id))

        config.move(from: IndexSet(integer: 0), to: watches.count)
        XCTAssertEqual(config.orderedIDs.last, watches[0].id)
        XCTAssertEqual(config.featuredOrderedIDs.last, watches[0].id)
    }

    func testSharePosterBackgroundThemeAndHideValues() {
        let watches = sampleWatches(count: 3)
        var config = SharePosterConfig.make(watches: watches, hidesValues: false)
        XCTAssertEqual(config.background, .obsidian)
        XCTAssertFalse(config.hidesValues)
        XCTAssertEqual(SharePosterBackground.allCases, [.obsidian, .deepForest, .warmCharcoal, .midnightNavy, .champagneIvory])
        XCTAssertEqual(SharePosterBackground.obsidian.title, "Black")
        XCTAssertEqual(SharePosterBackground.deepForest.title, "Deep Forest")
        XCTAssertEqual(SharePosterBackground.champagneIvory.title, "Champagne Ivory")

        config.background = .midnightNavy
        config.hidesValues = true
        XCTAssertEqual(config.background, .midnightNavy)
        XCTAssertTrue(config.hidesValues)

        let featured = config.featuredWatches(from: watches)
        let snapshot = CollectionShareSnapshot(
            watches: featured,
            collectionWatchCount: watches.count,
            totalValueCents: featured.reduce(0) { $0 + $1.valueCents },
            hidesValues: config.hidesValues,
            background: config.background,
            stamp: CollectionShareSnapshot.stampLabel()
        )
        XCTAssertEqual(snapshot.watchCount, 3)
        XCTAssertTrue(snapshot.hidesValues)
        XCTAssertEqual(snapshot.background, .midnightNavy)
        XCTAssertFalse(snapshot.stamp.isEmpty)
    }

    private func sampleWatches(count: Int) -> [CollectionShareWatch] {
        Array(SampleWatchCatalog.all.prefix(count)).enumerated().map { index, sample in
            CollectionShareWatch(
                id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", index + 1)) ?? UUID(),
                brand: sample.brand,
                model: sample.model,
                reference: sample.referenceNumber,
                artworkStyle: sample.artworkStyle,
                valueCents: sample.estimatedMarketValueCents
            )
        }
    }

    private func brightContentInsets(in image: CGImage, startYFraction: CGFloat) -> (left: CGFloat, right: CGFloat) {
        let width = image.width
        let height = image.height
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        var pixels = [UInt8](repeating: 0, count: height * bytesPerRow)
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return (0, 0)
        }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        let startY = Int(CGFloat(height) * startYFraction)
        var minX = width
        var maxX = 0
        for y in startY..<height {
            for x in 0..<width {
                let offset = (y * bytesPerRow) + (x * bytesPerPixel)
                let luminance = (0.2126 * CGFloat(pixels[offset]))
                    + (0.7152 * CGFloat(pixels[offset + 1]))
                    + (0.0722 * CGFloat(pixels[offset + 2]))
                if luminance > 90 {
                    minX = min(minX, x)
                    maxX = max(maxX, x)
                }
            }
        }
        let scale = CGFloat(width) / AppTheme.Layout.collectionShareCardWidth
        let left = CGFloat(minX) / scale
        let right = CGFloat(width - 1 - maxX) / scale
        return (left, right)
    }

    private func assertRenderedImages(hidesValues: Bool) {
        for count in [1, 3, 6] {
            let samples = Array(SampleWatchCatalog.all.prefix(count))
            XCTAssertEqual(samples.count, count)
            let snapshot = CollectionShareSnapshot.make(samples: samples, hidesValues: hidesValues)
            XCTAssertEqual(snapshot.watchCount, count)
            XCTAssertEqual(snapshot.hidesValues, hidesValues)

            for scheme: ColorScheme in [.light, .dark] {
                let image = CollectionShareRenderer.render(snapshot, colorScheme: scheme)
                XCTAssertNotNil(image, "Renderer returned nil for \(count) watches, hidesValues=\(hidesValues), \(scheme)")
                XCTAssertGreaterThan(image?.size.width ?? 0, 1)
                XCTAssertGreaterThan(image?.size.height ?? 0, 1)
                let png = image?.pngData()
                XCTAssertNotNil(png)
                XCTAssertGreaterThan(png?.count ?? 0, 1_000)
            }
        }
    }
}
