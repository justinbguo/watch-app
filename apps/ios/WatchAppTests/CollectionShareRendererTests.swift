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
        XCTAssertEqual(CollectionShareGrid.columnCount(for: 3), 3)
        XCTAssertEqual(CollectionShareGrid.columnCount(for: 6), 3)
        XCTAssertEqual(CollectionShareGrid.columnCount(for: 8), 3)
        XCTAssertEqual(AppTheme.Layout.collectionShareHeroArtwork, 220)
        XCTAssertGreaterThan(
            AppTheme.Layout.collectionShareHeroArtwork,
            AppTheme.Layout.collectionShareTrioArtwork
        )
        XCTAssertEqual(
            CollectionShareSnapshot.make(samples: Array(SampleWatchCatalog.all.prefix(1)), hidesValues: false).watchCountLabel,
            "1 watch"
        )
        XCTAssertEqual(
            CollectionShareSnapshot.make(samples: Array(SampleWatchCatalog.all.prefix(3)), hidesValues: true).watchCountLabel,
            "3 watches"
        )
    }

    func testStoryPosterDefaultsToObsidianAndCapsAtSixWatches() {
        let snapshot = CollectionShareSnapshot.make(
            samples: Array(SampleWatchCatalog.demoCollectionReferences),
            hidesValues: false
        )
        XCTAssertEqual(snapshot.colorway, .obsidian)
        XCTAssertEqual(snapshot.totalValueCents, 2_090_000)
        XCTAssertEqual(snapshot.watchCount, 3)
        XCTAssertEqual(CollectionShareColorway.allCases.count, 5)

        let capped = CollectionShareSnapshot.make(
            samples: Array(SampleWatchCatalog.all.prefix(8)),
            hidesValues: false,
            colorway: .emerald
        )
        XCTAssertEqual(capped.watchCount, 6)
        XCTAssertEqual(capped.colorway, .emerald)
        XCTAssertEqual(
            CollectionSharePosterLayout.centerArtwork(for: 3, canvasWidth: 360),
            202,
            accuracy: 0.1
        )
        XCTAssertEqual(
            CollectionSharePosterLayout.flankArtwork(for: 3, canvasWidth: 360),
            202 * 0.88,
            accuracy: 0.1
        )
    }

    func testShareRendererExportsNineBySixteenPoster() {
        let snapshot = CollectionShareSnapshot.make(
            samples: Array(SampleWatchCatalog.demoCollectionReferences),
            hidesValues: false
        )
        let image = CollectionShareRenderer.render(snapshot, colorScheme: .dark)
        XCTAssertNotNil(image)
        let width = image?.size.width ?? 0
        let height = image?.size.height ?? 0
        XCTAssertEqual(width, AppTheme.Layout.collectionShareCardWidth, accuracy: 0.5)
        XCTAssertEqual(height, AppTheme.Layout.collectionSharePosterHeight, accuracy: 0.5)
        XCTAssertEqual(height / width, 16.0 / 9.0, accuracy: 0.01)
    }

    func testShareRendererHandlesEmptyCollection() {
        let snapshot = CollectionShareSnapshot(watches: [], totalValueCents: 0, hidesValues: false)
        let image = CollectionShareRenderer.render(snapshot, colorScheme: .light)
        XCTAssertNotNil(image)
        XCTAssertGreaterThan(image?.size.width ?? 0, 0)
        XCTAssertGreaterThan(image?.pngData()?.count ?? 0, 0)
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
