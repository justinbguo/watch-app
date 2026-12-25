import UIKit
import XCTest
@testable import WatchApp

final class CatalogBrandMappingTests: XCTestCase {
    func testBundledCatalogContainsFourteenIconicWatches() {
        XCTAssertEqual(SampleWatchCatalog.all.count, 14)
        XCTAssertEqual(
            Set(SampleWatchCatalog.all.map(\.id)),
            [
                "rolex-submariner-124060",
                "omega-speedmaster-professional",
                "tudor-black-bay-58",
                "cartier-santos-medium",
                "seiko-skx007",
                "grand-seiko-snowflake",
                "ap-royal-oak-15500",
                "breitling-navitimer",
                "casio-gshock-oak",
                "iwc-portugieser",
                "jlc-reverso",
                "panerai-luminor",
                "patek-nautilus-5711",
                "tag-heuer-monaco"
            ]
        )
        for sample in SampleWatchCatalog.all {
            XCTAssertFalse(sample.movement.isEmpty, sample.id)
            XCTAssertFalse(sample.caseSize.isEmpty, sample.id)
            XCTAssertNotNil(UIImage(named: "watch-\(sample.id)"), sample.id)
        }
    }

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
        XCTAssertEqual(PricingCatalog.annual.rescue.monthlyDisplay, "$6.49/mo")
        XCTAssertEqual(PricingCatalog.annual.rescue.billedCents, 7_788)
        XCTAssertEqual(PricingCatalog.rescueDiscountPercent, 35)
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
