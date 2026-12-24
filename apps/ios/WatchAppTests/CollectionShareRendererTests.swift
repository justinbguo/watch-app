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

    func testShareGridBalancesEveryRow() {
        XCTAssertEqual(CollectionShareGrid.rowSizes(for: 0), [])
        XCTAssertEqual(CollectionShareGrid.rowSizes(for: 5), [3, 2])
        XCTAssertEqual(CollectionShareGrid.rowSizes(for: 7), [4, 3])
        XCTAssertEqual(CollectionShareGrid.rowSizes(for: 9), [3, 3, 3])
        XCTAssertEqual(CollectionShareGrid.rowSizes(for: 10), [4, 3, 3])
        XCTAssertEqual(CollectionShareGrid.rowSizes(for: 12), [4, 4, 4])
        for count in 1...12 {
            XCTAssertEqual(CollectionShareGrid.rowSizes(for: count).reduce(0, +), count)
        }
        XCTAssertFalse(CollectionShareGrid.usesTwoColumnList(for: 6))
        XCTAssertTrue(CollectionShareGrid.usesTwoColumnList(for: 7))
        XCTAssertTrue(CollectionShareGrid.usesFan(for: 3))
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
        XCTAssertEqual(SharePosterConfig.maxWatches, 12)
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

    func testSharePosterHeightHugsWatchCount() {
        let threeWatches = CollectionShareSnapshot.make(
            samples: Array(SampleWatchCatalog.all.prefix(3)),
            hidesValues: false
        )
        let sixWatches = CollectionShareSnapshot.make(
            samples: Array(SampleWatchCatalog.all.prefix(6)),
            hidesValues: false
        )
        let threeImage = CollectionShareRenderer.render(threeWatches, colorScheme: .dark)
        let sixImage = CollectionShareRenderer.render(sixWatches, colorScheme: .dark)
        XCTAssertNotNil(threeImage)
        XCTAssertNotNil(sixImage)
        XCTAssertLessThan(
            threeImage?.size.height ?? .greatestFiniteMagnitude,
            sixImage?.size.height ?? 0,
            "Three-watch poster should hug its content instead of leaving a tall gap"
        )
        XCTAssertLessThan(
            threeImage?.size.height ?? .greatestFiniteMagnitude,
            520
        )
    }

    /// Exports every poster plus one contact sheet. `share-mockups.sh` collects them.
    func testSharePosterMockupGallery() throws {
        var posters: [(count: Int, image: UIImage)] = []
        for count in 1...15 {
            let watches = sampleWatches(count: count)
            let featured = SharePosterConfig.make(watches: watches).featuredWatches(from: watches)
            let snapshot = CollectionShareSnapshot(
                watches: featured,
                collectionWatchCount: count,
                totalValueCents: featured.reduce(0) { $0 + $1.valueCents },
                hidesValues: false,
                background: .obsidian,
                stamp: "Dec 2026"
            )
            let image = try XCTUnwrap(CollectionShareRenderer.render(snapshot, colorScheme: .dark))
            posters.append((count, image))
            attach(image, named: String(format: "share-%02d", count))
        }
        attach(contactSheet(posters), named: "share-contact-sheet")
    }

    func testCollectionCountLaunchArgumentRequiresUITestMode() {
        XCTAssertEqual(LaunchConfiguration.collectionCount(in: ["-UITestMode", "-UITestCollectionCount", "9"]), 9)
        XCTAssertNil(LaunchConfiguration.collectionCount(in: ["-UITestCollectionCount", "9"]))
        XCTAssertNil(LaunchConfiguration.collectionCount(in: ["-UITestMode", "-UITestCollectionCount"]))
        XCTAssertNil(LaunchConfiguration.collectionCount(in: ["-UITestMode", "-UITestCollectionCount", "0"]))
    }

    func testSharePosterScalesAcrossOneToFifteenWatches() {
        var renderedHeights: [Int: CGFloat] = [:]

        for count in 1...15 {
            let watches = sampleWatches(count: count)
            let config = SharePosterConfig.make(watches: watches)
            let featured = config.featuredWatches(from: watches)
            let expectedFeatured = min(count, SharePosterConfig.maxWatches)
            XCTAssertEqual(featured.count, expectedFeatured, "Unexpected featured count for \(count) watches")

            let snapshot = CollectionShareSnapshot(
                watches: featured,
                collectionWatchCount: count,
                totalValueCents: featured.reduce(0) { $0 + $1.valueCents },
                hidesValues: false,
                background: .obsidian,
                stamp: "Dec 2026"
            )
            XCTAssertEqual(
                snapshot.watchCountLabel,
                expectedFeatured == 1 ? "1 watch" : "\(expectedFeatured) watches"
            )
            XCTAssertEqual(
                snapshot.moreLabel,
                count > SharePosterConfig.maxWatches ? "+\(count - SharePosterConfig.maxWatches) more" : nil
            )

            let image = CollectionShareRenderer.render(snapshot, colorScheme: .dark)
            XCTAssertNotNil(image, "Renderer returned nil for \(count) watches")
            guard let image else { continue }
            XCTAssertEqual(image.size.width, AppTheme.Layout.collectionShareCardWidth, accuracy: 0.5)
            XCTAssertGreaterThan(image.pngData()?.count ?? 0, 1_000)

            let estimated = CollectionSharePosterLayout.estimatedHeight(for: snapshot)
            XCTAssertEqual(
                image.size.height,
                estimated,
                accuracy: 4,
                "Estimated height drifted from rendered height at \(count) watches (rendered: \(image.size.height), estimated: \(estimated))"
            )
            renderedHeights[count] = image.size.height
        }

        for count in 1..<6 {
            XCTAssertLessThan(renderedHeights[count] ?? 0, renderedHeights[count + 1] ?? 0)
        }
        XCTAssertLessThanOrEqual(renderedHeights.values.max() ?? .infinity, 760, "Poster grew too tall for the studio")

        // Past the cap only the "+N more" text changes.
        for count in 14...15 {
            XCTAssertEqual(renderedHeights[count] ?? 0, renderedHeights[13] ?? 0, accuracy: 1)
        }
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

    func testSharePosterCapsFeaturedWatchesAtTwelve() {
        let config = SharePosterConfig.make(watches: sampleWatches(count: 14))
        XCTAssertEqual(config.featuredCount, 12)
        XCTAssertEqual(config.selectionLabel, "12 / 12 selected")

        let snapshot = CollectionShareSnapshot.make(samples: SampleWatchCatalog.all, hidesValues: false)
        XCTAssertEqual(snapshot.watchCount, 12)
        XCTAssertEqual(snapshot.collectionWatchCount, 14)
        XCTAssertEqual(snapshot.moreLabel, "+2 more")
        XCTAssertEqual(snapshot.watchCountLabel, "12 watches")
    }

    func testSharePosterRejectsAWatchPastTheCap() {
        let watches = sampleWatches(count: 14)
        var config = SharePosterConfig.make(watches: watches)
        let extra = watches[12].id
        XCTAssertFalse(config.canFeature(extra))
        config.toggleFeatured(extra)
        XCTAssertEqual(config.featuredCount, 12)
        XCTAssertFalse(config.isFeatured(extra))

        config.toggleFeatured(watches[0].id)
        XCTAssertEqual(config.featuredCount, 11)
        XCTAssertTrue(config.canFeature(extra))
        config.toggleFeatured(extra)
        XCTAssertEqual(config.featuredCount, 12)
        XCTAssertTrue(config.isFeatured(extra))
        XCTAssertFalse(config.isFeatured(watches[0].id))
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
        let catalog = SampleWatchCatalog.all
        return (0..<count).map { index in
            let sample = catalog[index % catalog.count]
            return CollectionShareWatch(
                id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", index + 1)) ?? UUID(),
                brand: sample.brand,
                model: sample.model,
                reference: sample.referenceNumber,
                artworkStyle: sample.artworkStyle,
                valueCents: sample.estimatedMarketValueCents
            )
        }
    }

    private func attach(_ image: UIImage, named name: String) {
        let attachment = XCTAttachment(image: image, quality: .original)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func contactSheet(_ posters: [(count: Int, image: UIImage)]) -> UIImage {
        let columns = 5
        let gap: CGFloat = 24
        let label: CGFloat = 36
        let cellWidth = AppTheme.Layout.collectionShareCardWidth
        let cellHeight = (posters.map(\.image.size.height).max() ?? 0) + label
        let rows = (posters.count + columns - 1) / columns
        let size = CGSize(
            width: CGFloat(columns) * (cellWidth + gap) + gap,
            height: CGFloat(rows) * (cellHeight + gap) + gap
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.black.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            for (index, poster) in posters.enumerated() {
                let x = gap + CGFloat(index % columns) * (cellWidth + gap)
                let y = gap + CGFloat(index / columns) * (cellHeight + gap)
                ("\(poster.count) owned" as NSString).draw(
                    at: CGPoint(x: x, y: y),
                    withAttributes: [.font: UIFont.boldSystemFont(ofSize: 22), .foregroundColor: UIColor.white]
                )
                poster.image.draw(at: CGPoint(x: x, y: y + label))
            }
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
        for count in [1, 3, 6, 12] {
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
