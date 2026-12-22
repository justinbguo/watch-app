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

final class WishlistDiscoveryTests: XCTestCase {
    func testForYouReturnsExactlyTenUniqueWatches() {
        let recommended = WishlistDiscovery.recommended(favoriteBrand: nil)
        XCTAssertEqual(recommended.count, 10)
        XCTAssertEqual(Set(recommended.map(\.id)).count, 10)
        XCTAssertEqual(recommended.map(\.id), Array(SampleWatchCatalog.all.prefix(10).map(\.id)))
    }

    func testFavoriteBrandIsPrioritizedWithoutDuplicates() {
        let recommended = WishlistDiscovery.recommended(favoriteBrand: "Rolex")
        XCTAssertEqual(recommended.count, 10)
        XCTAssertEqual(Set(recommended.map(\.id)).count, 10)

        let leadingRolex = recommended.prefix(WishlistDiscovery.favoriteBrandQuota)
        XCTAssertTrue(leadingRolex.allSatisfy { $0.brand == "Rolex" })
        XCTAssertEqual(leadingRolex.first?.id, SampleWatchCatalog.rolexSubmariner.id)
        XCTAssertTrue(recommended.contains(where: { $0.brand != "Rolex" }))
        XCTAssertTrue(recommended.contains(where: { $0.id == SampleWatchCatalog.omegaSpeedmaster.id }))
    }

    func testCasioOnboardingLabelMapsOntoCatalogCasioWatches() {
        XCTAssertEqual(WishlistDiscovery.catalogBrand(forFavorite: "Casio / G-Shock"), "Casio")
        let recommended = WishlistDiscovery.recommended(favoriteBrand: "Casio / G-Shock")
        XCTAssertEqual(recommended.count, 10)
        XCTAssertEqual(Set(recommended.map(\.id)).count, 10)
        XCTAssertEqual(recommended.first?.brand, "Casio")
        XCTAssertTrue(recommended.contains(where: { $0.id == SampleWatchCatalog.casioGShock.id }))
    }

    func testUnknownFavoriteBrandFallsBackToIconicTen() {
        let recommended = WishlistDiscovery.recommended(favoriteBrand: "A. Lange & Söhne")
        XCTAssertEqual(recommended.map(\.id), WishlistDiscovery.recommended(favoriteBrand: nil).map(\.id))
        XCTAssertNil(WishlistDiscovery.catalogBrand(forFavorite: "A. Lange & Söhne"))
    }

    func testBrandTabsFilterTheCatalogAndAllKeepsEveryBrand() {
        let rolex = WishlistDiscovery.watches(for: "Rolex", favoriteBrand: nil)
        XCTAssertFalse(rolex.isEmpty)
        XCTAssertTrue(rolex.allSatisfy { $0.brand == "Rolex" })
        XCTAssertTrue(rolex.contains(where: { $0.id == SampleWatchCatalog.rolexSubmariner.id }))

        let grandSeiko = WishlistDiscovery.watches(for: "Grand Seiko", favoriteBrand: "Omega")
        XCTAssertTrue(grandSeiko.allSatisfy { $0.brand == "Grand Seiko" })
        XCTAssertTrue(grandSeiko.contains(where: { $0.id == SampleWatchCatalog.grandSeikoSnowflake.id }))

        let all = WishlistDiscovery.watches(for: WishlistDiscovery.allTab, favoriteBrand: nil)
        XCTAssertEqual(all.count, WatchCatalog.references.count)
        let grouped = WishlistDiscovery.groupedByBrand(all)
        XCTAssertEqual(grouped.map(\.brand), WatchCatalog.brands)
        XCTAssertEqual(grouped.flatMap(\.watches).count, WatchCatalog.references.count)
    }

    func testBrandTabsOmitTheRedundantMakerPrefixOnDiscoveryCards() {
        XCTAssertTrue(WishlistDiscovery.omitsBrandPrefix(for: "Rolex"))
        XCTAssertTrue(WishlistDiscovery.omitsBrandPrefix(for: "Grand Seiko"))
        XCTAssertFalse(WishlistDiscovery.omitsBrandPrefix(for: WishlistDiscovery.forYouTab))
        XCTAssertFalse(WishlistDiscovery.omitsBrandPrefix(for: WishlistDiscovery.allTab))
        XCTAssertFalse(WishlistDiscovery.omitsBrandPrefix(for: WishlistDiscovery.savedTab))
    }

    func testDiscoveryTabsPutSavedBesideForYouAndDefaultToForYou() {
        XCTAssertEqual(WishlistDiscovery.defaultTab(savedCount: 0), "For you")
        XCTAssertEqual(WishlistDiscovery.tabs(savedCount: 0).first, "For you")
        XCTAssertFalse(WishlistDiscovery.tabs(savedCount: 0).contains("Saved"))

        let filled = WishlistDiscovery.tabs(savedCount: 2)
        XCTAssertEqual(Array(filled.prefix(3)), ["Saved", "For you", "All"])
        XCTAssertEqual(WishlistDiscovery.tabTitle("Saved", savedCount: 2), "Saved (2)")
        XCTAssertEqual(WishlistDiscovery.tabAccessibilityID("For you"), "wishlist-tab-For-you")
        XCTAssertEqual(WishlistDiscovery.tabAccessibilityID("Grand Seiko"), "wishlist-tab-Grand-Seiko")
        XCTAssertEqual(WishlistDiscovery.defaultTab(savedCount: 2), "For you")
    }

    func testSavedMatchingAndQuickAddDraftUseCatalogIdentity() {
        let sample = SampleWatchCatalog.grandSeikoSnowflake
        let draft = WishlistDiscovery.draft(from: sample)
        XCTAssertEqual(draft.brand, "Grand Seiko")
        XCTAssertEqual(draft.model, "Snowflake")
        XCTAssertEqual(draft.reference, "SBGA211")
        XCTAssertEqual(draft.estimatedPriceCents, sample.estimatedMarketValueCents)
        XCTAssertEqual(draft.catalogID, sample.id)

        let item = WishlistItem(
            id: UUID(),
            userID: UUID(),
            brand: "Grand Seiko",
            model: "Snowflake",
            reference: "SBGA211",
            photoURL: nil,
            estimatedPriceCents: 560_000,
            currencyCode: CurrencyMath.usd,
            rating: nil,
            notes: nil,
            createdAt: Date(),
            updatedAt: Date()
        )
        XCTAssertEqual(WishlistDiscovery.savedItem(matching: sample, in: [item])?.id, item.id)
        XCTAssertNil(
            WishlistDiscovery.savedItem(
                matching: SampleWatchCatalog.rolexSubmariner,
                in: [item]
            )
        )
    }
}
