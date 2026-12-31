import XCTest
@testable import WatchApp

final class PricingCatalogTests: XCTestCase {
    func testAnnualListPriceUsesExactIntegerCents() {
        let annual = PricingCatalog.annual
        XCTAssertEqual(annual.list.billedCents, 4_999)
        XCTAssertEqual(annual.list.monthlyCents, 416)
        XCTAssertEqual(PricingCatalog.monthlyEquivalentCents(annualCents: 4_999), 416)
        XCTAssertEqual(annual.list.monthlyDisplay, "$4.16/mo")
        XCTAssertEqual(annual.list.billedDisplay, "Billed $49.99/year")
        XCTAssertEqual(annual.list.annualDisplay, "$49.99/year")
        XCTAssertEqual(annual.savePercent, 58)
        XCTAssertEqual(annual.saveBadgeCopy, "Save 58%")
    }

    func testMonthlyListPriceUsesExactIntegerCents() {
        let monthly = PricingCatalog.monthly
        XCTAssertEqual(monthly.list.billedCents, 999)
        XCTAssertEqual(monthly.list.monthlyCents, 999)
        XCTAssertEqual(monthly.list.monthlyDisplay, "$9.99/mo")
        XCTAssertEqual(monthly.list.billedDisplay, "Billed monthly")
        XCTAssertEqual(monthly.period, .monthly)
        XCTAssertNil(monthly.savePercent)
    }

    func testLifetimeIsAOneTimePrice() {
        let lifetime = PricingCatalog.lifetime
        XCTAssertEqual(lifetime.list.billedCents, 14_999)
        XCTAssertEqual(lifetime.list.annualDisplay, "$149.99")
        XCTAssertEqual(lifetime.list.billedDisplay, "Pay once")
        XCTAssertEqual(lifetime.period, .lifetime)
        XCTAssertNil(lifetime.savePercent)
        XCTAssertNil(EntitlementState.Plan.lifetime.watchLimit)
    }

    func testAnnualRescueIsFiftyPercentOffWithoutFloatingPoint() {
        let annual = PricingCatalog.annual
        XCTAssertEqual(PricingCatalog.rescueDiscountPercent, 50)
        XCTAssertEqual(annual.rescue.monthlyCents, 208)
        XCTAssertEqual(annual.rescue.billedCents, 2_499)
        XCTAssertEqual(annual.rescue.monthlyDisplay, "$2.08/mo")
        XCTAssertEqual(annual.rescue.annualDisplay, "$24.99/year")
        XCTAssertEqual(annual.rescue.billedDisplay, "Billed $24.99/year")
        XCTAssertEqual(annual.rescueSavingsCents, 2_500)
        XCTAssertEqual(annual.list.billedCents - annual.rescue.billedCents, 2_500)
    }

    func testPaidPlansAndProductIDsCoverMonthlyAnnualLifetimeAndRescue() {
        XCTAssertEqual(PricingCatalog.paidPlans.map(\.plan), [.standardAnnual, .standardMonthly, .lifetime])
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
        XCTAssertEqual(
            PricingCatalog.productID(for: .lifetime, offer: .listPrice),
            "watchapp.standard.lifetime"
        )
        XCTAssertNil(PricingCatalog.productID(for: .free, offer: .listPrice))
        XCTAssertNil(PricingCatalog.planAndOffer(forProductID: "watchapp.premium.annual"))
        XCTAssertEqual(EntitlementState.Plan.standardAnnual.annualPriceCents, 4_999)
        XCTAssertEqual(EntitlementState.Plan.standardMonthly.annualPriceCents, 999)
        XCTAssertNil(EntitlementState.Plan.standardMonthly.watchLimit)
        XCTAssertNil(EntitlementState.Plan.standardAnnual.watchLimit)
        for plan in [EntitlementState.Plan.standardMonthly, .standardAnnual, .lifetime] {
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
        XCTAssertEqual(state.membershipCopy, "Annual plan · $4.16/mo · billed $49.99/year · unlimited watches")
        XCTAssertEqual(state.plan.profilePlanLabel, "Annual plan")
    }

    func testMonthlyMembershipCopyAndFreePlanLabel() {
        var monthly = EntitlementState.free()
        monthly.startTrial(plan: .standardMonthly, offer: .listPrice)
        XCTAssertEqual(monthly.membershipCopy, "Monthly plan · $9.99/mo · billed monthly · unlimited watches")
        XCTAssertEqual(EntitlementState.free().plan.profilePlanLabel, "Free plan · up to 10 watches")
        XCTAssertEqual(EntitlementState.free().membershipCopy, "Free plan · up to 10 watches")
        var lifetime = EntitlementState.free()
        lifetime.startTrial(plan: .lifetime)
        XCTAssertEqual(lifetime.status, .active)
        XCTAssertNil(lifetime.expiresAt)
        XCTAssertTrue(lifetime.grantsPaidAccess)
        XCTAssertEqual(lifetime.membershipCopy, "Lifetime plan · $149.99 · unlimited watches")
    }

    func testPaywallTitleFollowsTheGoalAndCopyLeadsWithLivePrices() {
        let titles = CollectorGoal.allCases.map { PaywallCopy.title(goal: $0) }
        XCTAssertEqual(Set(titles).count, CollectorGoal.allCases.count)
        XCTAssertEqual(PaywallCopy.title(goal: nil), PaywallCopy.defaultTitle)
        XCTAssertEqual(EntitlementState.Plan.free.watchLimit, 10)
        XCTAssertTrue(PaywallCopy.valueLine.contains("live prices"))
        XCTAssertTrue(PaywallCopy.valueLine.contains("Unlimited watches"))
        XCTAssertFalse(PaywallCopy.valueLine.localizedCaseInsensitiveContains("alert"))
        XCTAssertFalse(PaywallCopy.valueLine.localizedCaseInsensitiveContains("Timegrapher"))
    }

    func testPaywallTimelineShowsTheReminderAndTheChargeDates() throws {
        let now = Date(timeIntervalSince1970: 1_766_600_000)
        let steps = PaywallCopy.timeline(trialDays: 7, billedDisplay: "$49.99/year", now: now)
        let calendar = Calendar.current
        XCTAssertEqual(steps.map(\.day), [
            "Today",
            TrialReminder.shortDate(try XCTUnwrap(calendar.date(byAdding: .day, value: 5, to: now))),
            TrialReminder.shortDate(try XCTUnwrap(calendar.date(byAdding: .day, value: 7, to: now)))
        ])
        XCTAssertTrue(steps[1].detail.contains("if you allow it"))
        XCTAssertTrue(steps[2].detail.hasPrefix("$49.99/year"))
    }

    func testWholeDollarPricesDropTheCents() {
        XCTAssertEqual(PricingCatalog.formatMonthly(cents: 1_000), "$10/mo")
        XCTAssertEqual(PricingCatalog.formatMonthly(cents: 999), "$9.99/mo")
    }

    func testPaywallDisclosure() {
        XCTAssertEqual(PaywallCopy.startTrialTitle(trialDays: 7), "Start 7-day free trial")
        XCTAssertEqual(PaywallCopy.primaryCTATitle(plan: .standardAnnual, trialDays: 7), "Start 7-day free trial")
        XCTAssertEqual(PaywallCopy.primaryCTATitle(plan: .lifetime, trialDays: 7), "Unlock Lifetime")
        XCTAssertEqual(
            PaywallCopy.billingDisclosure(
                trialDays: 7,
                period: .annual,
                monthlyDisplay: "$4.16/mo",
                annualDisplay: "$49.99/year"
            ),
            "7-day free trial, then $49.99/year ($4.16/mo). Auto-renews until cancelled."
        )
        XCTAssertEqual(
            PaywallCopy.billingDisclosure(
                trialDays: 7,
                period: .lifetime,
                monthlyDisplay: "$149.99/mo",
                annualDisplay: "$149.99"
            ),
            "$149.99 once. Does not auto-renew."
        )
    }
}
