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

    func testHapticsStayDisabledInTests() {
        XCTAssertFalse(Haptics.isEnabled)
        Haptics.selection()
        Haptics.lightImpact()
        Haptics.mediumImpact()
        Haptics.success()
    }
}
