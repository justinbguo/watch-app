import XCTest
@testable import WatchApp

final class WishlistAddFlowTests: XCTestCase {
    func testCatalogSearchMatchesBrandModelAndReference() {
        XCTAssertEqual(WishlistAddFlow.filteredCatalog(query: "").count, WatchCatalog.references.count)
        XCTAssertEqual(
            WishlistAddFlow.filteredCatalog(query: "snowflake").map(\.id),
            [SampleWatchCatalog.grandSeikoSnowflake.id]
        )
        XCTAssertEqual(
            WishlistAddFlow.filteredCatalog(query: "124060").map(\.id),
            [SampleWatchCatalog.rolexSubmariner.id]
        )
        XCTAssertTrue(WishlistAddFlow.filteredCatalog(query: "no-such-watch").isEmpty)
    }

    func testCatalogDetailsDraftKeepsSampleIdentityAndCustomPrice() {
        let sample = SampleWatchCatalog.grandSeikoSnowflake
        let draft = WishlistAddFlow.draft(
            from: sample,
            targetPrice: "5400",
            notes: "  Wait for a full set  "
        )
        XCTAssertEqual(draft.brand, "Grand Seiko")
        XCTAssertEqual(draft.model, "Snowflake")
        XCTAssertEqual(draft.reference, "SBGA211")
        XCTAssertEqual(draft.estimatedPriceCents, 540_000)
        XCTAssertEqual(draft.notes, "Wait for a full set")
        XCTAssertEqual(draft.catalogID, sample.id)
        XCTAssertEqual(draft.artworkStyle, sample.artworkStyle)
    }

    func testCatalogDetailsDraftFallsBackToSampleMarketValue() {
        let sample = SampleWatchCatalog.tudorBlackBay58
        let draft = WishlistAddFlow.draft(from: sample, targetPrice: "", notes: " ")
        XCTAssertEqual(draft.estimatedPriceCents, sample.estimatedMarketValueCents)
        XCTAssertNil(draft.notes)
        XCTAssertEqual(draft.reference, "M79030N-0001")
    }

    func testCustomDraftRequiresBrandAndModel() {
        XCTAssertNil(
            WishlistAddFlow.customDraft(
                brand: " ",
                model: "Explorer",
                reference: "124270",
                targetPrice: "7000",
                notes: ""
            )
        )
        let draft = WishlistAddFlow.customDraft(
            brand: "Rolex",
            model: "Explorer",
            reference: "124270",
            targetPrice: "7000",
            notes: "Daily beater"
        )
        XCTAssertEqual(draft?.brand, "Rolex")
        XCTAssertEqual(draft?.model, "Explorer")
        XCTAssertEqual(draft?.estimatedPriceCents, 700_000)
        XCTAssertEqual(draft?.notes, "Daily beater")
        XCTAssertNil(draft?.catalogID)
    }

    func testTwoStepCatalogSavePersistsTargetPriceAndNotes() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WatchAppWishlistFlow-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let service = LocalWatchAppService(directory: directory)
        let sample = SampleWatchCatalog.grandSeikoSnowflake
        let draft = WishlistAddFlow.draft(from: sample, targetPrice: "5600", notes: "Full set")
        let saved = try service.addWishlistItem(draft)

        XCTAssertEqual(saved.brand, "Grand Seiko")
        XCTAssertEqual(saved.model, "Snowflake")
        XCTAssertEqual(saved.estimatedPriceCents, 560_000)
        XCTAssertEqual(saved.notes, "Full set")
        XCTAssertEqual(service.loadSnapshot().wishlist.count, 1)
        XCTAssertTrue(service.loadSnapshot().events.contains(where: { $0.name == "wishlist_added" }))
    }

    func testCatalogSelectionAdvancesToDetailsInTheSameSheet() {
        XCTAssertTrue(WishlistAddFlow.showsCatalogPicker(for: .catalog, isEditing: false))
        XCTAssertEqual(WishlistAddFlow.stepAfterSelectingCatalogSample(), .catalogDetails)
        XCTAssertFalse(WishlistAddFlow.showsCatalogPicker(for: .catalogDetails, isEditing: false))
        XCTAssertFalse(WishlistAddFlow.showsIdentityFields(for: .catalogDetails, isEditing: false))
        XCTAssertEqual(WishlistAddFlow.stepAfterLeavingDetails(), .catalog)
        XCTAssertEqual(WishlistAddFlow.stepAfterChoosingCustom(), .custom)
        XCTAssertTrue(WishlistAddFlow.showsIdentityFields(for: .custom, isEditing: false))
        XCTAssertFalse(WishlistAddFlow.showsCatalogPicker(for: .edit, isEditing: true))
        XCTAssertTrue(WishlistAddFlow.showsIdentityFields(for: .edit, isEditing: true))
    }
}
