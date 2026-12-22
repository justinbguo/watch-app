import XCTest
@testable import WatchApp

final class PricingCatalogTests: XCTestCase {
    func testAnnualListPriceUsesExactIntegerCents() {
        let annual = PricingCatalog.annual
        XCTAssertEqual(annual.list.billedCents, 11_988)
        XCTAssertEqual(annual.list.monthlyCents, 999)
        XCTAssertEqual(PricingCatalog.monthlyEquivalentCents(annualCents: 11_988), 999)
        XCTAssertEqual(annual.list.monthlyDisplay, "$9.99/mo")
        XCTAssertEqual(annual.list.billedDisplay, "Billed $119.88/year")
        XCTAssertEqual(annual.list.annualDisplay, "$119.88/year")
        XCTAssertEqual(annual.savePercent, 50)
        XCTAssertEqual(annual.saveBadgeCopy, "Save 50%")
    }

    func testMonthlyListPriceUsesExactIntegerCents() {
        let monthly = PricingCatalog.monthly
        XCTAssertEqual(monthly.list.billedCents, 1_999)
        XCTAssertEqual(monthly.list.monthlyCents, 1_999)
        XCTAssertEqual(monthly.list.monthlyDisplay, "$19.99/mo")
        XCTAssertEqual(monthly.list.billedDisplay, "Billed monthly")
        XCTAssertEqual(monthly.period, .monthly)
        XCTAssertNil(monthly.savePercent)
    }

    func testAnnualSaveBadgeAnchorsAgainstTheMonthlyRunRate() {
        let monthlyYearCents = PricingCatalog.monthly.list.monthlyCents * PricingCatalog.monthsPerYear
        XCTAssertEqual(monthlyYearCents, 23_988)
        XCTAssertEqual(PricingCatalog.annual.list.billedCents, 11_988)
        XCTAssertEqual(PricingCatalog.annualSavePercent, 50)
        XCTAssertEqual(PricingCatalog.annual.saveBadgeCopy, "Save 50%")
        // $9.99 × 12 = $119.88, which is $0.06 under half of $19.99 × 12.
        XCTAssertEqual((monthlyYearCents / 2) - PricingCatalog.annual.list.billedCents, 6)
        XCTAssertLessThan(PricingCatalog.annual.list.billedCents, monthlyYearCents)
    }

    func testAnnualRescueIsThirtyFivePercentOffMonthlyEquivalentWithoutFloatingPoint() {
        let annual = PricingCatalog.annual
        XCTAssertEqual(PricingCatalog.rescueDiscountPercent, 35)
        XCTAssertEqual(PricingCatalog.rescueMonthlyCents(listMonthlyCents: 999), 649)
        XCTAssertEqual(annual.rescue.monthlyCents, 649)
        XCTAssertEqual(annual.rescue.billedCents, 7_788)
        XCTAssertEqual(annual.rescue.monthlyDisplay, "$6.49/mo")
        XCTAssertEqual(annual.rescue.annualDisplay, "$77.88/year")
        XCTAssertEqual(annual.rescue.billedDisplay, "Billed $77.88/year")
        XCTAssertEqual(annual.rescueSavingsCents, 4_200)
        XCTAssertEqual(annual.list.billedCents - annual.rescue.billedCents, 4_200)
    }

    func testMonthlyFormattingKeepsCentsOnlyWhenNeeded() {
        XCTAssertEqual(PricingCatalog.formatMonthly(cents: 999), "$9.99/mo")
        XCTAssertEqual(PricingCatalog.formatMonthly(cents: 1_999), "$19.99/mo")
        XCTAssertEqual(PricingCatalog.formatMonthly(cents: 649), "$6.49/mo")
        XCTAssertEqual(PricingCatalog.formatAnnual(cents: 11_988), "$119.88")
        XCTAssertEqual(PricingCatalog.formatAnnual(cents: 7_788), "$77.88")
        XCTAssertEqual(PricingCatalog.formatMonthly(cents: 1_000), "$10/mo")
    }

    func testPaidPlansAndProductIDsCoverMonthlyAnnualAndRescue() {
        XCTAssertEqual(PricingCatalog.paidPlans.map(\.plan), [.standardAnnual, .standardMonthly])
        XCTAssertEqual(
            PricingCatalog.productID(for: .standardAnnual, offer: .listPrice),
            "watchapp.standard.annual"
        )
        XCTAssertEqual(
            PricingCatalog.productID(for: .standardMonthly, offer: .listPrice),
            "watchapp.standard.monthly"
        )
        XCTAssertEqual(
            PricingCatalog.productID(for: .standardAnnual, offer: .rescue),
            "watchapp.standard.annual.rescue"
        )
        XCTAssertNil(PricingCatalog.productID(for: .free, offer: .listPrice))
        XCTAssertEqual(EntitlementState.Plan.standardAnnual.annualPriceCents, 11_988)
        XCTAssertEqual(EntitlementState.Plan.standardMonthly.annualPriceCents, 1_999)
        XCTAssertEqual(EntitlementState.Plan.standardMonthly.watchLimit, 10)
        XCTAssertEqual(EntitlementState.Plan.standardAnnual.watchLimit, 10)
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
        XCTAssertEqual(state.membershipCopy, "Annual plan · $9.99/mo · billed $119.88/year · up to 10 watches")
        XCTAssertEqual(state.plan.profilePlanLabel, "Annual plan")
    }

    func testMonthlyMembershipCopyAndFreePlanLabel() {
        var monthly = EntitlementState.free()
        monthly.startTrial(plan: .standardMonthly, offer: .listPrice)
        XCTAssertEqual(monthly.membershipCopy, "Monthly plan · $19.99/mo · billed monthly · up to 10 watches")
        XCTAssertEqual(EntitlementState.free().plan.profilePlanLabel, "Free plan")
        XCTAssertEqual(EntitlementState.free().membershipCopy, "Free plan · up to 3 watches")
    }

    func testPaywallCopyNeverMentionsWearHistory() {
        XCTAssertFalse(PaywallCopy.mentionsWearHistory)
        XCTAssertFalse(PaywallCopy.title.localizedCaseInsensitiveContains("wear"))
        XCTAssertFalse(PaywallCopy.subtitle.localizedCaseInsensitiveContains("wear"))
        for bullet in PaywallCopy.valueBullets {
            XCTAssertFalse(bullet.localizedCaseInsensitiveContains("wear"))
        }
        let branded = PaywallCopy.goalCopy(
            favoriteBrand: "Rolex",
            collectorGoal: nil,
            yearlyCollectTarget: nil,
            primaryFrustration: nil
        )
        XCTAssertEqual(branded, "Built around Rolex.")
        XCTAssertFalse(branded?.localizedCaseInsensitiveContains("wear history") ?? true)
    }

    func testPaywallFooterAndHeroTokensStayCompact() {
        XCTAssertEqual(PaywallCopy.title, "Keep the full collection in view")
        XCTAssertEqual(PaywallCopy.subtitle, "Track value, cost, and the market in one private collection.")
        XCTAssertFalse(PaywallCopy.subtitle.contains("\n"))
        XCTAssertEqual(PricingCatalog.paidPlans.map(\.plan), [.standardAnnual, .standardMonthly])
        XCTAssertEqual(PricingCatalog.monthly.list.monthlyDisplay, "$19.99/mo")
        XCTAssertEqual(PaywallCopy.startTrialTitle(trialDays: 7), "Start 7-day free trial")
        XCTAssertEqual(
            PaywallCopy.billingDisclosure(
                trialDays: 7,
                isMonthly: false,
                monthlyDisplay: "$9.99/mo",
                annualDisplay: "$119.88/year"
            ),
            "7-day free trial, then $119.88/year ($9.99/mo). Auto-renews until cancelled."
        )
        XCTAssertEqual(AppTheme.Layout.paywallFooterSize, 11)
        XCTAssertEqual(PricingCatalog.annual.list.billedDisplay, "Billed $119.88/year")
        XCTAssertFalse(PricingCatalog.annual.list.billedDisplay.contains("\n"))
    }

    func testNotificationPromptCopyStaysQuietAndCollectorSpecific() {
        XCTAssertEqual(NotificationPromptCopy.title, "A quiet note when values move")
        XCTAssertEqual(NotificationPromptCopy.enable, "Enable reminders")
        XCTAssertEqual(NotificationPromptCopy.notNow, "Not now")
        XCTAssertEqual(NotificationPromptCopy.previewTitle, "Submariner 124060")
        XCTAssertEqual(NotificationPromptCopy.previewDelta, "+$320 this month")
        XCTAssertFalse(NotificationPromptCopy.subtitle.localizedCaseInsensitiveContains("wear"))
    }
}
