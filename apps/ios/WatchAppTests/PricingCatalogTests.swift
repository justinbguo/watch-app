import XCTest
@testable import WatchApp

final class PricingCatalogTests: XCTestCase {
    func testStandardListPriceUsesExactIntegerCents() {
        let standard = PricingCatalog.standard
        XCTAssertEqual(standard.list.annualCents, 12_000)
        XCTAssertEqual(standard.list.monthlyCents, 1_000)
        XCTAssertEqual(PricingCatalog.monthlyEquivalentCents(annualCents: 12_000), 1_000)
        XCTAssertEqual(standard.list.monthlyDisplay, "$10/mo")
        XCTAssertEqual(standard.list.billedAnnuallyDisplay, "Billed $120/year")
        XCTAssertEqual(standard.list.annualDisplay, "$120/year")
    }

    func testPremiumListPriceUsesExactIntegerCents() {
        let premium = PricingCatalog.premium
        XCTAssertEqual(premium.list.annualCents, 36_000)
        XCTAssertEqual(premium.list.monthlyCents, 3_000)
        XCTAssertEqual(PricingCatalog.monthlyEquivalentCents(annualCents: 36_000), 3_000)
        XCTAssertEqual(premium.list.monthlyDisplay, "$30/mo")
        XCTAssertEqual(premium.list.billedAnnuallyDisplay, "Billed $360/year")
        XCTAssertEqual(premium.list.annualDisplay, "$360/year")
    }

    func testStandardRescueIsThirtyFivePercentOffWithoutFloatingPoint() {
        let standard = PricingCatalog.standard
        XCTAssertEqual(PricingCatalog.rescueDiscountPercent, 35)
        XCTAssertEqual(PricingCatalog.rescueAnnualCents(listAnnualCents: 12_000), 7_800)
        XCTAssertEqual(standard.rescue.annualCents, 7_800)
        XCTAssertEqual(standard.rescue.monthlyCents, 650)
        XCTAssertEqual(standard.rescue.monthlyDisplay, "$6.50/mo")
        XCTAssertEqual(standard.rescue.annualDisplay, "$78/year")
        XCTAssertEqual(standard.rescue.billedAnnuallyDisplay, "Billed $78/year")
        XCTAssertEqual(standard.rescueSavingsCents, 4_200)
        XCTAssertEqual(standard.rescueSavingsDisplay, "$42")
        XCTAssertEqual(standard.list.annualCents - standard.rescue.annualCents, 4_200)
    }

    func testPremiumRescueIsThirtyFivePercentOffWithoutFloatingPoint() {
        let premium = PricingCatalog.premium
        XCTAssertEqual(PricingCatalog.rescueAnnualCents(listAnnualCents: 36_000), 23_400)
        XCTAssertEqual(premium.rescue.annualCents, 23_400)
        XCTAssertEqual(premium.rescue.monthlyCents, 1_950)
        XCTAssertEqual(premium.rescue.monthlyDisplay, "$19.50/mo")
        XCTAssertEqual(premium.rescue.annualDisplay, "$234/year")
        XCTAssertEqual(premium.rescue.billedAnnuallyDisplay, "Billed $234/year")
        XCTAssertEqual(premium.rescueSavingsCents, 12_600)
        XCTAssertEqual(premium.rescueSavingsDisplay, "$126")
        XCTAssertEqual(premium.list.annualCents - premium.rescue.annualCents, 12_600)
    }

    func testMonthlyFormattingKeepsCentsOnlyWhenNeeded() {
        XCTAssertEqual(PricingCatalog.formatMonthly(cents: 1_000), "$10/mo")
        XCTAssertEqual(PricingCatalog.formatMonthly(cents: 3_000), "$30/mo")
        XCTAssertEqual(PricingCatalog.formatMonthly(cents: 650), "$6.50/mo")
        XCTAssertEqual(PricingCatalog.formatMonthly(cents: 1_950), "$19.50/mo")
        XCTAssertEqual(PricingCatalog.formatAnnual(cents: 7_800), "$78")
        XCTAssertEqual(PricingCatalog.formatAnnual(cents: 23_400), "$234")
    }

    func testPaidPlansAndProductIDsCoverListAndRescueOffers() {
        XCTAssertEqual(PricingCatalog.paidPlans.map(\.plan), [.standardAnnual, .premiumAnnual])
        XCTAssertEqual(
            PricingCatalog.productID(for: .standardAnnual, offer: .listPrice),
            "watchapp.standard.annual"
        )
        XCTAssertEqual(
            PricingCatalog.productID(for: .standardAnnual, offer: .rescue),
            "watchapp.standard.annual.rescue"
        )
        XCTAssertEqual(
            PricingCatalog.productID(for: .premiumAnnual, offer: .rescue),
            "watchapp.premium.annual.rescue"
        )
        XCTAssertNil(PricingCatalog.productID(for: .free, offer: .listPrice))
        XCTAssertEqual(EntitlementState.Plan.standardAnnual.annualPriceCents, 12_000)
        XCTAssertEqual(EntitlementState.Plan.premiumAnnual.annualPriceCents, 36_000)
    }

    func testLegacyEntitlementStateDecodesWithoutRescueFields() throws {
        let json = """
        {"plan":"standardAnnual","status":"active","updatedAt":"2026-12-20T00:00:00Z"}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let state = try decoder.decode(EntitlementState.self, from: Data(json.utf8))
        XCTAssertEqual(state.plan, .standardAnnual)
        XCTAssertEqual(state.offer, .listPrice)
        XCTAssertNil(state.lastPurchasedOffer)
        XCTAssertEqual(state.membershipCopy, "Standard · $10/mo · billed $120/year · up to 10 watches")
    }
}
