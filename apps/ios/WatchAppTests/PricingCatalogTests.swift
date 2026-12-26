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
        XCTAssertNil(EntitlementState.Plan.standardMonthly.watchLimit)
        XCTAssertNil(EntitlementState.Plan.standardAnnual.watchLimit)
        for plan in [EntitlementState.Plan.standardMonthly, .standardAnnual] {
            var state = EntitlementState.free()
            state.plan = plan
            XCTAssertTrue(state.canAddWatch(currentCount: CollectionSize.slots), "A full onboarding box fits every paid plan")
        }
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
        XCTAssertEqual(state.membershipCopy, "Annual plan · $9.99/mo · billed $119.88/year · unlimited watches")
        XCTAssertEqual(state.plan.profilePlanLabel, "Annual plan")
    }

    func testMonthlyMembershipCopyAndFreePlanLabel() {
        var monthly = EntitlementState.free()
        monthly.startTrial(plan: .standardMonthly, offer: .listPrice)
        XCTAssertEqual(monthly.membershipCopy, "Monthly plan · $19.99/mo · billed monthly · unlimited watches")
        XCTAssertEqual(EntitlementState.free().plan.profilePlanLabel, "Free plan")
        XCTAssertEqual(EntitlementState.free().membershipCopy, "Free plan · up to 3 watches")
    }

    func testPaywallTitleFollowsTheGoalAndBulletsOnlySellRoom() {
        let titles = CollectorGoal.allCases.map { PaywallCopy.title(goal: $0) }
        XCTAssertEqual(Set(titles).count, CollectorGoal.allCases.count)
        XCTAssertEqual(PaywallCopy.title(goal: nil), PaywallCopy.defaultTitle)
        XCTAssertEqual(EntitlementState.Plan.free.watchLimit, 3)
        XCTAssertTrue(PaywallCopy.valueLine.hasSuffix("Free holds 3."))
    }

    func testPaywallTimelineShowsTheReminderAndTheChargeDates() throws {
        let now = Date(timeIntervalSince1970: 1_766_600_000)
        let steps = PaywallCopy.timeline(trialDays: 7, billedDisplay: "$119.88/year", now: now)
        let calendar = Calendar.current
        XCTAssertEqual(steps.map(\.day), [
            "Today",
            TrialReminder.shortDate(try XCTUnwrap(calendar.date(byAdding: .day, value: 5, to: now))),
            TrialReminder.shortDate(try XCTUnwrap(calendar.date(byAdding: .day, value: 7, to: now)))
        ])
        XCTAssertTrue(steps[1].detail.contains("if you allow it"))
        XCTAssertTrue(steps[2].detail.hasPrefix("$119.88/year"))
    }

    func testPaywallPricesAndDisclosure() {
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
    }
}
