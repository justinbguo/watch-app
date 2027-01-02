import XCTest
@testable import WatchApp

final class ManualWatchEntryTests: XCTestCase {
    func testCustomWatchRequiresBothNamesButNoReferenceOrValuation() {
        XCTAssertFalse(ManualWatchEntry.canContinue(brand: " \n", model: "Watch"))
        XCTAssertFalse(ManualWatchEntry.canContinue(brand: "Baltic", model: " \n"))
        XCTAssertTrue(ManualWatchEntry.canContinue(brand: " Baltic ", model: " Aquascaphe "))
        let result = ManualWatchEntry.identification(brand: " Baltic ", model: " Aquascaphe\n", reference: "", selected: nil)
        XCTAssertEqual(result.brand, "Baltic")
        XCTAssertEqual(result.model, "Aquascaphe")
        XCTAssertNil(result.estimatedMarketValueCents)
        XCTAssertNil(result.catalogID)
        XCTAssertTrue(result.historicalSeries.isEmpty)
    }

    func testSuggestionsRespectEveryEnteredFieldAndSupportReferences() {
        let sample = SampleWatchCatalog.rolexSubmariner
        let catalog = [sample, SampleWatchCatalog.omegaSpeedmaster]
        XCTAssertEqual(ManualWatchEntry.suggestions(brand: "rolex", model: "sub", reference: "124", in: catalog), [sample])
        XCTAssertEqual(ManualWatchEntry.suggestions(brand: "", model: "", reference: "124060", in: catalog), [sample])
        XCTAssertTrue(ManualWatchEntry.suggestions(brand: "Omega", model: "Submariner", reference: "", in: catalog).isEmpty)
        XCTAssertTrue(ManualWatchEntry.suggestions(brand: "", model: "", reference: "", in: catalog).isEmpty)
    }

    func testChoosingACatalogNameNeverImportsSamplePricesOrInventedHistory() {
        let sample = SampleWatchCatalog.rolexSubmariner
        let result = ManualWatchEntry.identification(brand: "rolex", model: sample.model, reference: sample.referenceNumber, selected: sample)
        XCTAssertEqual(result.catalogID, sample.id)
        XCTAssertEqual(result.artworkStyle, sample.artworkStyle)
        XCTAssertEqual(result.confidence, 0)
        XCTAssertNil(result.scan)
        XCTAssertNil(result.estimatedMarketValueCents)
        XCTAssertTrue(result.historicalSeries.isEmpty)
    }

    func testEditingAnyIdentityFieldDropsTheSelectedArtwork() {
        let sample = SampleWatchCatalog.rolexSubmariner
        for (brand, model, reference) in [("Tudor", sample.model, sample.referenceNumber),
                                         (sample.brand, "Sea-Dweller", sample.referenceNumber),
                                         (sample.brand, sample.model, "Other reference")] {
            let result = ManualWatchEntry.identification(brand: brand, model: model, reference: reference, selected: sample)
            XCTAssertNil(result.catalogID)
            XCTAssertEqual(result.artworkStyle, .generic)
        }
    }

    func testOptionalAmountsPreserveCentsZeroAndDatabaseBounds() {
        XCTAssertNil(ManualWatchEntry.amountError(" \n", label: "Value"))
        XCTAssertNil(ManualWatchEntry.amountCents(""))
        XCTAssertEqual(ManualWatchEntry.amountCents("0"), 0)
        XCTAssertEqual(ManualWatchEntry.amountCents(" $1,234.56 "), 123456)
        XCTAssertEqual(ManualWatchEntry.amountCents("0.01"), 1)
        XCTAssertEqual(ManualWatchEntry.amountCents("9,999,999,999.99"), 999999999999)
        for invalid in ["-10", "abc", ".", "1.234", "1,2", "1.2.3", "10000000000", String(repeating: "9", count: 200)] {
            XCTAssertNil(ManualWatchEntry.amountCents(invalid), invalid)
            XCTAssertNotNil(ManualWatchEntry.amountError(invalid, label: "Value"), invalid)
        }
    }
}
