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

    func testFavoriteBrandMapsToTheMatchingDemoWatch() {
        let expected: [(String, String)] = [
            ("Rolex", SampleWatchCatalog.rolexSubmariner.id),
            ("Omega", SampleWatchCatalog.omegaSpeedmaster.id),
            ("Audemars Piguet", SampleWatchCatalog.apRoyalOak.id),
            ("Patek Philippe", SampleWatchCatalog.patekNautilus.id),
            ("Cartier", SampleWatchCatalog.cartierSantos.id),
            ("Tudor", SampleWatchCatalog.tudorBlackBay58.id),
            ("Seiko", SampleWatchCatalog.seikoSKX.id),
            ("Grand Seiko", SampleWatchCatalog.grandSeikoSnowflake.id),
            ("Jaeger-LeCoultre", SampleWatchCatalog.jlcReverso.id),
            ("IWC", SampleWatchCatalog.iwcPortugieser.id),
            ("Breitling", SampleWatchCatalog.breitlingNavitimer.id),
            ("TAG Heuer", SampleWatchCatalog.tagHeuerMonaco.id),
            ("Panerai", SampleWatchCatalog.paneraiLuminor.id),
            ("Casio / G-Shock", SampleWatchCatalog.casioGShock.id),
            ("A. Lange & Söhne", SampleWatchCatalog.rolexSubmariner.id),
            ("Vacheron Constantin", SampleWatchCatalog.rolexSubmariner.id),
            ("Tissot", SampleWatchCatalog.rolexSubmariner.id),
            ("Hamilton", SampleWatchCatalog.rolexSubmariner.id)
        ]
        XCTAssertEqual(expected.count, 18)
        for (brand, watchID) in expected {
            XCTAssertEqual(
                WatchmakerBrand.demoWatch(forFavoriteBrand: brand).id,
                watchID,
                brand
            )
        }
        XCTAssertEqual(
            WatchmakerBrand.demoWatch(forFavoriteBrand: nil).id,
            SampleWatchCatalog.rolexSubmariner.id
        )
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
        XCTAssertNotNil(UIImage(named: "rescue-gift-3d"))
        for brand in WatchmakerBrand.allCases {
            XCTAssertNotNil(UIImage(named: brand.logoAssetName), brand.logoAssetName)
        }
        for marketplace in MarketplaceBrand.allCases {
            XCTAssertNotNil(UIImage(named: marketplace.logoAssetName), marketplace.logoAssetName)
        }
        XCTAssertNotNil(UIImage(named: "logo-ebay"))
        if let ebay = UIImage(named: "logo-ebay") {
            XCTAssertEqual(ebay.size.width, ebay.size.height)
        }
        XCTAssertNotNil(UIImage(named: "brand-casio"))
    }
}
