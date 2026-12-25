import XCTest
@testable import WatchApp

final class WishlistWatchTests: XCTestCase {
    private let sample = SampleWatchCatalog.grandSeikoSnowflake

    private func savedItem(target: Int? = 560_000, notes: String? = nil, brand: String = "Grand Seiko") -> WishlistItem {
        WishlistItem(
            id: UUID(),
            userID: UUID(),
            brand: brand,
            model: "Snowflake",
            reference: "SBGA211",
            photoURL: nil,
            estimatedPriceCents: target,
            currencyCode: CurrencyMath.usd,
            rating: nil,
            notes: notes,
            createdAt: Date(),
            updatedAt: Date()
        )
    }

    func testCatalogWatchAndItsSavedItemResolveToEachOther() {
        let item = savedItem()
        XCTAssertEqual(WishlistWatch(sample: sample).savedItem(in: [item])?.id, item.id)
        XCTAssertEqual(WishlistWatch(item: item).sample?.id, sample.id)
        XCTAssertNil(WishlistWatch(sample: SampleWatchCatalog.rolexSubmariner).savedItem(in: [item]))
    }

    func testCustomWatchStillMatchesAfterItIsRemovedAndSavedAgain() {
        let watch = WishlistWatch(item: savedItem(brand: "Kurono"))
        XCTAssertNil(watch.sample)
        XCTAssertNil(watch.marketValueCents)
        let savedAgain = savedItem(brand: "Kurono")
        XCTAssertEqual(watch.savedItem(in: [savedAgain])?.id, savedAgain.id)
    }

    func testFormStartsAtMarketValueThenFollowsTheSavedTarget() {
        let market = sample.estimatedMarketValueCents
        XCTAssertEqual(WishlistForm(item: nil, marketValueCents: market).targetCents, market)
        let item = savedItem(target: 540_050, notes: "Full set")
        let form = WishlistForm(item: item, marketValueCents: market)
        XCTAssertEqual(form.targetPrice, "5400.50")
        XCTAssertFalse(form.differs(from: item), "Opening a saved watch is not an edit")
        XCTAssertEqual(WishlistForm(item: savedItem(target: nil), marketValueCents: market).targetPrice, "")
    }

    func testFormRejectsTextThatIsNotAPrice() {
        var form = WishlistForm(item: savedItem(), marketValueCents: nil)
        for bad in ["12.345", "abc", "-50"] {
            form.targetPrice = bad
            XCTAssertFalse(form.hasValidTarget, bad)
        }
        form.targetPrice = " "
        XCTAssertTrue(form.hasValidTarget)
        XCTAssertNil(form.applied(to: savedItem()).estimatedPriceCents)
    }

    func testTargetCaptionComparesWithMarketValue() {
        var form = WishlistForm(item: savedItem(target: 540_000), marketValueCents: 580_000)
        XCTAssertEqual(form.targetCaption(marketValueCents: 580_000), "$400 below market value.")
        form.targetPrice = "6000"
        XCTAssertEqual(form.targetCaption(marketValueCents: 580_000), "$200 above market value.")
        form.targetPrice = "5800"
        XCTAssertEqual(form.targetCaption(marketValueCents: 580_000), "Same as market value.")
        form.targetPrice = ""
        XCTAssertEqual(form.targetCaption(marketValueCents: 580_000), "Set the price you want to pay.")
    }

    func testSavedTargetAndNotesPersist() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WatchAppWishlistWatch-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let service = LocalWatchAppService(directory: directory)
        let saved = try service.addWishlistItem(
            WishlistWatch(sample: sample).draft(targetCents: 560_000, notes: "  Full set  ")
        )
        XCTAssertEqual(saved.estimatedPriceCents, 560_000)
        XCTAssertEqual(saved.notes, "Full set")

        var form = WishlistForm(item: saved, marketValueCents: sample.estimatedMarketValueCents)
        form.targetPrice = "5400"
        try service.updateWishlistItem(form.applied(to: saved))
        let reloaded = try XCTUnwrap(LocalWatchAppService(directory: directory).loadSnapshot().wishlist.first)
        XCTAssertEqual(reloaded.estimatedPriceCents, 540_000)
        XCTAssertEqual(reloaded.notes, "Full set")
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
        let draft = WishlistWatch(sample: sample).quickSaveDraft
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
