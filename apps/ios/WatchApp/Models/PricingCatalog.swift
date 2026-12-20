import Foundation

/// Single source of truth for plan prices, `$/mo` equivalents, and the 35%-off
/// first-year rescue offer. Every amount is integer cents.
enum PricingCatalog {
    static let monthsPerYear = 12
    static let rescueDiscountPercent = 35
    static let rescuePayPercent = 100 - rescueDiscountPercent

    struct OfferPricing: Equatable {
        var annualCents: Int
        var monthlyCents: Int

        var monthlyDisplay: String {
            PricingCatalog.formatMonthly(cents: monthlyCents)
        }

        var annualDisplay: String {
            "\(PricingCatalog.formatAnnual(cents: annualCents))/year"
        }

        var billedAnnuallyDisplay: String {
            "Billed \(PricingCatalog.formatAnnual(cents: annualCents))/year"
        }
    }

    struct PlanPricing: Equatable {
        var plan: EntitlementState.Plan
        var displayName: String
        var watchLimitCopy: String
        var list: OfferPricing
        var rescue: OfferPricing
        var rescueSavingsCents: Int
        var listProductID: String
        var rescueProductID: String

        var rescueSavingsDisplay: String {
            PricingCatalog.formatAnnual(cents: rescueSavingsCents)
        }

        func offerPricing(_ offer: EntitlementState.Offer) -> OfferPricing {
            offer == .rescue ? rescue : list
        }

        func productID(for offer: EntitlementState.Offer) -> String {
            offer == .rescue ? rescueProductID : listProductID
        }
    }

    static let standard = makePlan(
        plan: .standardAnnual,
        displayName: "Standard",
        watchLimitCopy: "Up to 10 watches",
        annualCents: 12_000,
        listProductID: "watchapp.standard.annual",
        rescueProductID: "watchapp.standard.annual.rescue"
    )

    static let premium = makePlan(
        plan: .premiumAnnual,
        displayName: "Premium",
        watchLimitCopy: "Unlimited watches",
        annualCents: 36_000,
        listProductID: "watchapp.premium.annual",
        rescueProductID: "watchapp.premium.annual.rescue"
    )

    static let paidPlans: [PlanPricing] = [standard, premium]

    static func pricing(for plan: EntitlementState.Plan) -> PlanPricing? {
        switch plan {
        case .free:
            return nil
        case .standardAnnual:
            return standard
        case .premiumAnnual:
            return premium
        }
    }

    static func monthlyEquivalentCents(annualCents: Int) -> Int {
        annualCents / monthsPerYear
    }

    static func rescueAnnualCents(listAnnualCents: Int) -> Int {
        (listAnnualCents * rescuePayPercent) / 100
    }

    static func rescueSavingsCents(listAnnualCents: Int) -> Int {
        listAnnualCents - rescueAnnualCents(listAnnualCents: listAnnualCents)
    }

    static func formatMonthly(cents: Int) -> String {
        "\(formatUSD(cents: cents))/mo"
    }

    static func formatAnnual(cents: Int) -> String {
        formatUSD(cents: cents)
    }

    static func productID(for plan: EntitlementState.Plan, offer: EntitlementState.Offer) -> String? {
        pricing(for: plan)?.productID(for: offer)
    }

    private static func formatUSD(cents: Int) -> String {
        CurrencyMath.formatUSD(cents: cents, includeCents: cents % 100 != 0)
    }

    private static func makePlan(
        plan: EntitlementState.Plan,
        displayName: String,
        watchLimitCopy: String,
        annualCents: Int,
        listProductID: String,
        rescueProductID: String
    ) -> PlanPricing {
        let rescueAnnual = rescueAnnualCents(listAnnualCents: annualCents)
        return PlanPricing(
            plan: plan,
            displayName: displayName,
            watchLimitCopy: watchLimitCopy,
            list: OfferPricing(
                annualCents: annualCents,
                monthlyCents: monthlyEquivalentCents(annualCents: annualCents)
            ),
            rescue: OfferPricing(
                annualCents: rescueAnnual,
                monthlyCents: monthlyEquivalentCents(annualCents: rescueAnnual)
            ),
            rescueSavingsCents: rescueSavingsCents(listAnnualCents: annualCents),
            listProductID: listProductID,
            rescueProductID: rescueProductID
        )
    }
}
