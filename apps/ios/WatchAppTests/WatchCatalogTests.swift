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

    func testAllTabGroupsLinesByBrandInMakerOrder() {
        let groups = WatchCatalog.linesGroupedByBrand()
        XCTAssertEqual(groups.map(\.brand), WatchCatalog.brands)
        XCTAssertEqual(groups.first?.brand, "Rolex")
        XCTAssertTrue(groups.contains(where: { $0.brand == "Patek Philippe" }))
        XCTAssertTrue(groups.contains(where: { $0.brand == "Audemars Piguet" }))
        XCTAssertTrue(groups.contains(where: { $0.brand == "Cartier" }))
        XCTAssertTrue(groups.contains(where: { $0.brand == "Tudor" }))
        XCTAssertTrue(groups.contains(where: { $0.brand == "Omega" }))

        let rolex = groups.first { $0.brand == "Rolex" }
        XCTAssertEqual(Set(rolex?.lines.map(\.name) ?? []), Set(WatchCatalog.lines(brand: "Rolex").map(\.name)))
        XCTAssertTrue(rolex?.lines.allSatisfy { $0.brand == "Rolex" } ?? false)
        XCTAssertEqual(groups.flatMap(\.lines).count, WatchCatalog.lines(brand: WatchCatalog.allBrandsTitle).count)
        XCTAssertEqual(rolex?.accessibilityIdentifier, "catalog-brand-Rolex")
        XCTAssertEqual(
            groups.first { $0.brand == "Grand Seiko" }?.accessibilityIdentifier,
            "catalog-brand-Grand-Seiko"
        )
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

final class AddWatchFlowTests: XCTestCase {
    func testAddWatchStartsOnCameraThenSearchOrCatalog() {
        XCTAssertEqual(AddWatchFlow.initialStage, .camera)
        XCTAssertEqual(AddWatchFlow.stageAfterOpeningSearch(), .search)
        XCTAssertEqual(AddWatchFlow.stageAfterOpeningCatalog(), .catalog)
        XCTAssertEqual(AddWatchFlow.stageAfterCapture(), .building)
        XCTAssertEqual(AddWatchFlow.stageAfterIdentification(), .result)
        XCTAssertEqual(AddWatchFlow.stageAfterResult(), .confirm)
        XCTAssertTrue(AddWatchFlow.returnsToCamera(from: .search))
        XCTAssertTrue(AddWatchFlow.returnsToCamera(from: .catalog))
        XCTAssertFalse(AddWatchFlow.returnsToCamera(from: .camera))
    }

    func testAddWatchCameraUsesFullScreenHalideChrome() {
        XCTAssertTrue(AddWatchFlow.usesFullScreenChrome(for: .camera))
        XCTAssertFalse(AddWatchFlow.usesFullScreenChrome(for: .search))
        XCTAssertFalse(AddWatchFlow.usesFullScreenChrome(for: .catalog))
        XCTAssertFalse(AddWatchFlow.usesFullScreenChrome(for: .building))
        XCTAssertFalse(AddWatchFlow.usesFullScreenChrome(for: .result))
        XCTAssertFalse(AddWatchFlow.usesFullScreenChrome(for: .confirm))
        XCTAssertEqual(AddWatchFlow.cameraAlignCaption, "Align watch dial")
        XCTAssertEqual(AddWatchFlow.cameraModeTitles, ["Camera", "Search", "Browse", "Manual"])
        XCTAssertTrue(AddWatchFlow.cameraModeTitles.allSatisfy { !$0.contains("\n") && $0.count <= 6 })
    }

    func testAddWatchCameraSourceKeepsHalideHUDAndExistingIdentifiers() throws {
        var root = URL(fileURLWithPath: #filePath)
        var capture: URL?
        while root.path != "/" {
            let candidate = root.appendingPathComponent("apps/ios/WatchApp/Features/Collection/AddWatchSheet.swift")
            if FileManager.default.fileExists(atPath: candidate.path) {
                capture = candidate
                break
            }
            root.deleteLastPathComponent()
        }
        let source = try String(contentsOf: try XCTUnwrap(capture), encoding: .utf8)
        XCTAssertTrue(source.contains("Align watch dial") || source.contains("cameraAlignCaption"))
        XCTAssertTrue(source.contains("add-watch-camera-stage"))
        XCTAssertTrue(source.contains("add-watch-shutter"))
        XCTAssertTrue(source.contains("add-watch-open-search"))
        XCTAssertTrue(source.contains("add-watch-open-catalog"))
        XCTAssertTrue(source.contains("enter-manually"))
        XCTAssertTrue(source.contains("add-watch-close"))
        XCTAssertTrue(source.contains("add-watch-torch"))
        XCTAssertTrue(source.contains("add-watch-library"))
        XCTAssertFalse(source.contains("Photograph the watch"))
        XCTAssertFalse(source.contains("Fill the frame with the dial"))
        XCTAssertFalse(source.contains("AppTheme.Color.accent, lineWidth: 4"))
        XCTAssertTrue(source.contains(".lineLimit(1)"))
        XCTAssertTrue(source.contains(".fixedSize(horizontal: true, vertical: false)"))
    }

    func testCustomPopupStylesCoverCardAndFullCardFlows() {
        XCTAssertEqual(CustomPopupStyle.card.rawValue, "card")
        XCTAssertEqual(CustomPopupStyle.fullCard.rawValue, "fullCard")
        XCTAssertEqual(CustomPopupStyle.fullScreen.rawValue, "fullScreen")
        XCTAssertEqual(CustomPopupStyle.tray.rawValue, "tray")
        XCTAssertNotEqual(CustomPopupStyle.card, CustomPopupStyle.fullCard)
        XCTAssertTrue(CustomPopupStyle.card.hugsContent)
        XCTAssertFalse(CustomPopupStyle.fullCard.hugsContent)
        XCTAssertFalse(CustomPopupStyle.fullScreen.hugsContent)
        XCTAssertFalse(CustomPopupStyle.tray.hugsContent)
    }
}
