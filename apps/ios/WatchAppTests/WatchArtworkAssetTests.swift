import UIKit
import XCTest
@testable import WatchApp

final class WatchArtworkAssetTests: XCTestCase {
    func testNormalizedSlugLowercasesAndHyphenates() {
        XCTAssertEqual(WatchArtworkAsset.normalizedSlug("Rolex Submariner 124060"), "rolex-submariner-124060")
        XCTAssertEqual(WatchArtworkAsset.normalizedSlug("310.30.42.50.01.001"), "310-30-42-50-01-001")
        XCTAssertEqual(WatchArtworkAsset.normalizedSlug("  SKX007K2  "), "skx007k2")
    }

    func testCatalogMatchNeedsAnIDAnExactReferenceOrAnExactName() {
        for sample in WatchCatalog.references {
            XCTAssertEqual(WatchArtworkAsset.catalogMatch(slug: sample.id)?.id, sample.id)
            XCTAssertEqual(
                WatchArtworkAsset.catalogMatch(brand: sample.brand, reference: sample.referenceNumber)?.referenceNumber,
                sample.referenceNumber
            )
        }
        for sample in SampleWatchCatalog.all {
            XCTAssertEqual(WatchArtworkAsset.catalogMatch(watchName: sample.displayName)?.id, sample.id)
        }
        XCTAssertNil(WatchArtworkAsset.catalogMatch(brand: "Omega", reference: "124060"), "Another maker's reference")
        XCTAssertNil(WatchArtworkAsset.catalogMatch(brand: "Rolex", reference: ""), "A brand alone names no watch")
        XCTAssertNil(
            WatchArtworkAsset.catalogMatch(brand: "Rolex", reference: "16610LV", watchName: "Rolex Submariner"),
            "A reference that misses must not fall back to the name"
        )
    }

    func testBundledCollectibleWatchAssetsResolveFromCatalog() {
        XCTAssertEqual(WatchArtworkAsset.bundledCatalogAssetNames.count, 28)
        for sample in WatchCatalog.renderedReferences {
            let assetName = "watch-\(sample.id)"
            XCTAssertNotNil(UIImage(named: assetName), "Missing bundled asset \(assetName)")
            for isOwned in [true, false] {
                XCTAssertEqual(WatchArtworkAsset.bundledImageName(slug: sample.id, isOwned: isOwned), assetName)
            }
        }
    }

    /// Listings may borrow a cutout from the same line. A watch someone owns may not.
    func testAnOwnedWatchNeverBorrowsAnotherWatchesCutout() {
        let same = [
            "rolex-submariner-126610ln": "watch-rolex-submariner-124060",
            "omega-speedmaster-sapphire": "watch-omega-speedmaster-professional",
            "cartier-santos-large": "watch-cartier-santos-medium"
        ]
        let rendered = Set(WatchCatalog.renderedReferences.map(\.id))
        for sample in WatchCatalog.references where !rendered.contains(sample.id) {
            XCTAssertEqual(WatchArtworkAsset.bundledImageName(slug: sample.id, isOwned: true), same[sample.id], sample.id)
        }
    }

    func testAScanDecidesThePictureInsteadOfTheReference() {
        let green = WatchArtworkView(
            brand: "Rolex", reference: "126334", picture: WatchPicture(key: "green", scanID: "s", modelID: "m")
        )
        XCTAssertNil(green.bundledImageName, "The bundled 126334 has a blue dial")
        let blue = WatchArtworkView(brand: "Rolex", picture: WatchPicture(bundledID: "rolex-datejust-126334"))
        XCTAssertEqual(blue.bundledImageName, "watch-rolex-datejust-126334")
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

    /// An unregistered font falls back to the system one without an error.
    func testBundledFontsLoad() {
        for weight: AppTheme.Typography.Weight in [.regular, .medium, .semibold, .bold] {
            XCTAssertTrue(AppTheme.Typography.isCustomInterAvailable(weight: weight), "Inter \(weight)")
            XCTAssertTrue(AppTheme.Typography.isCustomMonoAvailable(weight: weight), "JetBrains Mono \(weight)")
        }
        XCTAssertTrue(AppTheme.Typography.isCustomInstrumentSerifAvailable(), "Instrument Serif Regular")
    }

    func testLaunchLogoResolvesAtSplashPointSize() {
        let image = UIImage(named: "LaunchLogo")
        XCTAssertNotNil(image, "Missing LaunchLogo asset")
        XCTAssertEqual(image?.size.width, AppTheme.Layout.splashLogo)
        XCTAssertEqual(image?.size.height, AppTheme.Layout.splashLogo)
    }

    func testSplashStartsOnTheLaunchScreenFrameAndEndsClear() {
        XCTAssertEqual(SplashBurst.logo(at: 0), SplashBurst.Pose())
        XCTAssertEqual(SplashBurst.overlayOpacity(at: 0), 1)
        XCTAssertEqual(SplashBurst.overlayOpacity(at: SplashBurst.duration), 0)
        for face in SplashCubeFace.allCases {
            XCTAssertEqual(SplashBurst.face(face, at: 0).offset, .zero)
        }
    }

    func testSplashWatchesStaySpreadOutAndOnScreen() {
        for size in [CGSize(width: 375, height: 667), CGSize(width: 393, height: 852), CGSize(width: 440, height: 956)] {
            let screen = CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height)
            let centers = SplashBurst.slots.indices.map {
                SplashBurst.watch($0, at: SplashBurst.fullyOpen, in: size).offset
            }
            for (index, center) in centers.enumerated() {
                XCTAssertTrue(
                    screen.insetBy(dx: 40, dy: 40).contains(CGPoint(x: center.width, y: center.height)),
                    "\(SplashBurst.slots[index].id) leaves a \(size) screen"
                )
                for other in centers.indices where other > index {
                    let gap = hypot(center.width - centers[other].width, center.height - centers[other].height)
                    XCTAssertGreaterThan(gap, 70, "\(SplashBurst.slots[index].id) crowds \(SplashBurst.slots[other].id)")
                }
            }
        }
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
