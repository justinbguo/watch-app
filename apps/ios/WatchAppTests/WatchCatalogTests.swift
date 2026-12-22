import XCTest
@testable import WatchApp

final class WatchCatalogTests: XCTestCase {
    func testBrandsIncludeAllAndCatalogMakers() {
        XCTAssertEqual(WatchCatalog.allBrandsTitle, "All")
        XCTAssertTrue(WatchCatalog.brands.contains("Rolex"))
        XCTAssertTrue(WatchCatalog.brands.contains("Grand Seiko"))
        XCTAssertTrue(WatchCatalog.brands.contains("Casio"))
        XCTAssertEqual(WatchCatalog.brands.first, "Rolex")
    }

    func testRolexLinesIncludeTheMajorFamilies() {
        let names = Set(WatchCatalog.lines(brand: "Rolex").map(\.name))
        XCTAssertTrue(names.contains("Submariner"))
        XCTAssertTrue(names.contains("Datejust"))
        XCTAssertTrue(names.contains("Daytona"))
        XCTAssertTrue(names.contains("GMT-Master II"))
        let submariner = WatchCatalog.lines(brand: "Rolex").first { $0.name == "Submariner" }
        XCTAssertEqual(submariner?.references.count, 2)
        XCTAssertEqual(submariner?.referenceCountLabel, "2 refs")
    }

    func testSearchMatchesBrandModelAndReferenceAcrossTheExpandedCatalog() {
        XCTAssertEqual(
            WatchCatalog.search("126300").map(\.id),
            ["rolex-datejust-126300"]
        )
        XCTAssertTrue(WatchCatalog.search("snowflake").contains(where: { $0.id == SampleWatchCatalog.grandSeikoSnowflake.id }))
        XCTAssertTrue(WatchCatalog.search("no-such-watch").isEmpty)
    }

    func testExtraReferencesReuseBundledLineArtwork() {
        let extra = WatchCatalog.reference(id: "rolex-submariner-126610ln")
        XCTAssertEqual(extra?.referenceNumber, "126610LN")
        XCTAssertEqual(WatchCatalog.bundledArtworkID(for: extra!), SampleWatchCatalog.rolexSubmariner.id)
        XCTAssertNil(WatchCatalog.bundledArtworkID(for: WatchCatalog.reference(id: "rolex-datejust-126300")!))
    }

    func testIconicCatalogStaysAtFourteenBundledWatches() {
        XCTAssertEqual(SampleWatchCatalog.all.count, 14)
        XCTAssertGreaterThan(WatchCatalog.references.count, SampleWatchCatalog.all.count)
    }
}

final class ConfirmWatchPresentationTests: XCTestCase {
    func testMatchedIdentificationKeepsIdentityReadOnly() {
        let identification = SampleWatchCatalog.cartierSantos.identification(confidence: 0.92)
        XCTAssertFalse(ConfirmWatchPresentation.allowsIdentityEditing(identification: identification))
        XCTAssertEqual(
            ConfirmWatchPresentation.watchValueCents(estimatedValue: "7200", identification: identification),
            720_000
        )
        XCTAssertEqual(SampleWatchCatalog.cartierSantos.estimatedMarketValueCents, 720_000)
    }

    func testManualEntryKeepsIdentityEditable() {
        let identification = PlaceholderWatchIdentifier.identify(sampleID: nil, photoData: nil)
        XCTAssertTrue(ConfirmWatchPresentation.allowsIdentityEditing(identification: identification))
        XCTAssertTrue(ConfirmWatchPresentation.allowsIdentityEditing(identification: nil))
        XCTAssertEqual(
            ConfirmWatchPresentation.watchValueCents(estimatedValue: "", identification: identification),
            0
        )
    }

    func testWatchValueStaysDistinctFromCollectionTotal() {
        let identification = SampleWatchCatalog.cartierSantos.identification(confidence: 0.92)
        let watchValue = ConfirmWatchPresentation.watchValueCents(
            estimatedValue: "7200",
            identification: identification
        )
        let collectionTotal = 2_810_000 + watchValue
        XCTAssertEqual(watchValue, 720_000)
        XCTAssertNotEqual(watchValue, collectionTotal)
        XCTAssertEqual(collectionTotal, 3_530_000)
    }
}
