import UIKit
import XCTest
@testable import WatchApp

final class WatchArtworkAssetTests: XCTestCase {
    func testNormalizedSlugLowercasesAndHyphenates() {
        XCTAssertEqual(WatchArtworkAsset.normalizedSlug("Rolex Submariner 124060"), "rolex-submariner-124060")
        XCTAssertEqual(WatchArtworkAsset.normalizedSlug("310.30.42.50.01.001"), "310-30-42-50-01-001")
        XCTAssertEqual(WatchArtworkAsset.normalizedSlug("  SKX007K2  "), "skx007k2")
    }

    func testSlugJoinsBrandModelAndReference() {
        XCTAssertEqual(
            WatchArtworkAsset.slug(brand: "Grand Seiko", model: "Snowflake", reference: "SBGA211"),
            "grand-seiko-snowflake-sbga211"
        )
        XCTAssertNil(WatchArtworkAsset.slug(brand: nil, model: " ", reference: nil))
    }

    func testCandidateAssetNamesPreferCatalogSlugThenReference() {
        let names = WatchArtworkAsset.candidateAssetNames(
            slug: "rolex-submariner-124060",
            brand: "Rolex",
            model: "Submariner",
            reference: "124060",
            style: .submariner
        )
        XCTAssertEqual(names.first, "watch-rolex-submariner-124060")
        XCTAssertTrue(names.contains("watch-124060"))
        XCTAssertTrue(names.contains("watch-submariner"))
    }

    func testCatalogMatchResolvesSeedWatchesFromBrandModelAndFeedName() {
        for sample in SampleWatchCatalog.all {
            let fromBrandModel = WatchArtworkAsset.catalogMatch(
                slug: WatchArtworkAsset.slug(
                    brand: sample.brand,
                    model: sample.model,
                    reference: sample.referenceNumber
                ),
                brand: sample.brand,
                model: sample.model,
                reference: sample.referenceNumber,
                style: sample.artworkStyle
            )
            XCTAssertEqual(fromBrandModel?.id, sample.id)

            let fromFeedName = WatchArtworkAsset.catalogMatch(
                slug: nil,
                brand: nil,
                model: nil,
                reference: nil,
                style: sample.artworkStyle,
                watchName: sample.displayName
            )
            XCTAssertEqual(fromFeedName?.id, sample.id)
        }
    }

    func testBundledCollectibleWatchAssetsResolveFromCatalog() {
        XCTAssertEqual(WatchArtworkAsset.bundledCatalogAssetNames.count, 14)
        for sample in SampleWatchCatalog.all {
            let assetName = "watch-\(sample.id)"
            XCTAssertNotNil(
                UIImage(named: assetName),
                "Missing bundled asset \(assetName)"
            )
            XCTAssertEqual(
                WatchArtworkAsset.bundledImageName(
                    slug: sample.id,
                    brand: sample.brand,
                    model: sample.model,
                    reference: sample.referenceNumber,
                    style: sample.artworkStyle
                ),
                assetName
            )
            XCTAssertEqual(
                WatchArtworkAsset.bundledImageName(
                    slug: WatchArtworkAsset.slug(
                        brand: sample.brand,
                        model: sample.model,
                        reference: sample.referenceNumber
                    ),
                    brand: sample.brand,
                    model: sample.model,
                    reference: sample.referenceNumber,
                    style: sample.artworkStyle,
                    watchName: sample.displayName
                ),
                assetName
            )
        }
    }

    func testBundledWatchCutoutsFillAlmostTheFullImageHeight() {
        for sample in SampleWatchCatalog.all {
            let assetName = "watch-\(sample.id)"
            guard let image = UIImage(named: assetName), let cgImage = image.cgImage else {
                XCTFail("Missing bundled asset \(assetName)")
                continue
            }
            let fill = alphaFillRatio(of: cgImage)
            XCTAssertGreaterThanOrEqual(
                fill.height,
                0.94,
                "\(assetName) watch height fill \(fill.height) should stay near the trimmed cutout"
            )
            XCTAssertGreaterThan(fill.width, 0.30, "\(assetName) lost horizontal watch content")
            XCTAssertGreaterThan(cgImage.height, cgImage.width, "\(assetName) should stay a tall cutout")
        }
    }

    func testLaunchLogoResolvesAtSplashPointSize() {
        let image = UIImage(named: "LaunchLogo")
        XCTAssertNotNil(image, "Missing LaunchLogo asset")
        XCTAssertEqual(image?.size.width, AppTheme.Layout.splashLogo)
        XCTAssertEqual(image?.size.height, AppTheme.Layout.splashLogo)
    }

    func testHapticsStayDisabledInTests() {
        XCTAssertFalse(Haptics.isEnabled)
        Haptics.selection()
        Haptics.lightImpact()
        Haptics.mediumImpact()
        Haptics.success()
    }

    private func alphaFillRatio(of cgImage: CGImage) -> (width: CGFloat, height: CGFloat) {
        let width = cgImage.width
        let height = cgImage.height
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
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var minX = width
        var minY = height
        var maxX = 0
        var maxY = 0
        for y in 0..<height {
            for x in 0..<width {
                let alpha = pixels[(y * bytesPerRow) + (x * bytesPerPixel) + 3]
                if alpha > 0 {
                    minX = min(minX, x)
                    minY = min(minY, y)
                    maxX = max(maxX, x)
                    maxY = max(maxY, y)
                }
            }
        }
        guard maxX >= minX, maxY >= minY else { return (0, 0) }
        return (
            CGFloat(maxX - minX + 1) / CGFloat(width),
            CGFloat(maxY - minY + 1) / CGFloat(height)
        )
    }
}
