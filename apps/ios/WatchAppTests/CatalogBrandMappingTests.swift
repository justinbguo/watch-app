import UIKit
import XCTest
@testable import WatchApp

final class CatalogBrandMappingTests: XCTestCase {
    func testEveryCatalogWatchHasABrandLogo() {
        for sample in SampleWatchCatalog.all {
            let logo = WatchmakerBrand.logoAssetName(forWatchBrand: sample.brand)
            XCTAssertNotNil(logo.flatMap { UIImage(named: $0) }, sample.brand)
        }
        XCTAssertNil(WatchmakerBrand.logoAssetName(forWatchBrand: "Unknown Maker"))
        XCTAssertNil(WatchmakerBrand.logoAssetName(forWatchBrand: nil))
    }

    func testPrimaryPaywallCloseRoutesToRescueOncePerSession() {
        XCTAssertEqual(
            PaywallFlow.destinationAfterPrimaryClose(rescueOfferedThisSession: false),
            .rescue
        )
        XCTAssertEqual(
            PaywallFlow.destinationAfterPrimaryClose(rescueOfferedThisSession: true),
            .free
        )
    }

    func testStyleAIconsPromoAndBrandLogosAreBundled() {
        for name in StyleAIconName.all {
            XCTAssertNotNil(UIImage(named: name), name)
        }
        XCTAssertNotNil(UIImage(named: "rescue-gift-lid"))
        XCTAssertNotNil(UIImage(named: "rescue-gift-base"))
        for brand in WatchmakerBrand.allCases {
            XCTAssertNotNil(UIImage(named: brand.logoAssetName), brand.logoAssetName)
        }
        XCTAssertNotNil(UIImage(named: "brand-casio"))
    }
}
