import XCTest
@testable import WatchApp

final class WatchCatalogTests: XCTestCase {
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
        XCTAssertEqual(
            WatchCatalog.bundledArtworkID(for: WatchCatalog.reference(id: "rolex-datejust-126300")!),
            "rolex-datejust-126334"
        )
        XCTAssertNil(WatchCatalog.bundledArtworkID(for: WatchCatalog.reference(id: "seiko-presage-srpb41")!))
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
        let identification = WatchIdentificationResult.manual
        XCTAssertTrue(ConfirmWatchPresentation.allowsIdentityEditing(identification: identification))
        XCTAssertTrue(ConfirmWatchPresentation.allowsIdentityEditing(identification: nil))
        XCTAssertNil(ConfirmWatchPresentation.watchValueCents(estimatedValue: "", identification: identification))
    }

    func testWatchValueStaysDistinctFromCollectionTotal() throws {
        let identification = SampleWatchCatalog.cartierSantos.identification(confidence: 0.92)
        let watchValue = try XCTUnwrap(ConfirmWatchPresentation.watchValueCents(
            estimatedValue: "7200",
            identification: identification
        ))
        let collectionTotal = 2_810_000 + watchValue
        XCTAssertEqual(watchValue, 720_000)
        XCTAssertNotEqual(watchValue, collectionTotal)
        XCTAssertEqual(collectionTotal, 3_530_000)
    }
}
