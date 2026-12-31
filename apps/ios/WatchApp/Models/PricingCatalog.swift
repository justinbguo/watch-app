import Foundation

/// Single source of truth for Monthly, Annual, and Lifetime prices, `$/mo`
/// equivalents, the 58% annual savings anchor, and the 50%-off first-year
/// rescue offer. Every amount is integer cents.
enum PricingCatalog {
    static let monthsPerYear = 12
    static let annualSavePercent = 58
    static let rescueDiscountPercent = 50
    static let rescuePayPercent = 100 - rescueDiscountPercent

    enum BillingPeriod: String, Equatable {
        case monthly
        case annual
        case lifetime
    }

    struct OfferPricing: Equatable {
        var billedCents: Int
        var monthlyCents: Int
        var period: BillingPeriod

        var monthlyDisplay: String {
            PricingCatalog.formatMonthly(cents: monthlyCents)
        }

        var billedDisplay: String {
            switch period {
            case .monthly:
                return "Billed monthly"
            case .annual:
                return "Billed \(PricingCatalog.formatAnnual(cents: billedCents))/year"
            case .lifetime:
                return "Pay once"
            }
        }

        var billedAnnuallyDisplay: String { billedDisplay }

        var annualDisplay: String {
            switch period {
            case .monthly:
                return "\(PricingCatalog.formatAnnual(cents: billedCents))/month"
            case .annual:
                return "\(PricingCatalog.formatAnnual(cents: billedCents))/year"
            case .lifetime:
                return PricingCatalog.formatAnnual(cents: billedCents)
            }
        }
    }

    struct PlanPricing: Equatable {
        var plan: EntitlementState.Plan
        var displayName: String
        var watchLimitCopy: String
        var period: BillingPeriod
        var list: OfferPricing
        var rescue: OfferPricing
        var rescueSavingsCents: Int
        var savePercent: Int?
        var listProductID: String
        var rescueProductID: String

        var rescueSavingsDisplay: String {
            PricingCatalog.formatAnnual(cents: rescueSavingsCents)
        }

        var saveBadgeCopy: String? {
            guard let savePercent else { return nil }
            return "Save \(savePercent)%"
        }

        func offerPricing(_ offer: EntitlementState.Offer) -> OfferPricing {
            offer == .rescue ? rescue : list
        }

        func productID(for offer: EntitlementState.Offer) -> String {
            offer == .rescue ? rescueProductID : listProductID
        }
    }

    static let monthly = PlanPricing(
        plan: .standardMonthly,
        displayName: "Monthly",
        watchLimitCopy: "Unlimited watches",
        period: .monthly,
        list: OfferPricing(billedCents: 999, monthlyCents: 999, period: .monthly),
        rescue: OfferPricing(billedCents: 999, monthlyCents: 999, period: .monthly),
        rescueSavingsCents: 0,
        savePercent: nil,
        listProductID: "watchapp.standard.monthly",
        rescueProductID: "watchapp.standard.monthly"
    )

    static let annual = PlanPricing(
        plan: .standardAnnual,
        displayName: "Annual",
        watchLimitCopy: "Unlimited watches",
        period: .annual,
        list: OfferPricing(billedCents: 4_999, monthlyCents: 416, period: .annual),
        rescue: OfferPricing(
            billedCents: 2_499,
            monthlyCents: 208,
            period: .annual
        ),
        rescueSavingsCents: 2_500,
        savePercent: annualSavePercent,
        listProductID: "watchapp.standard.annual",
        rescueProductID: "watchapp.standard.annual.rescue"
    )

    static let lifetime = PlanPricing(
        plan: .lifetime,
        displayName: "Lifetime",
        watchLimitCopy: "Unlimited watches",
        period: .lifetime,
        list: OfferPricing(billedCents: 14_999, monthlyCents: 14_999, period: .lifetime),
        rescue: OfferPricing(billedCents: 14_999, monthlyCents: 14_999, period: .lifetime),
        rescueSavingsCents: 0,
        savePercent: nil,
        listProductID: "watchapp.standard.lifetime",
        rescueProductID: "watchapp.standard.lifetime"
    )

    /// Paywall cards: Annual first so it stays the pre-selected focus.
    static let paidPlans: [PlanPricing] = [annual, monthly, lifetime]

    static var standard: PlanPricing { annual }

    static func pricing(for plan: EntitlementState.Plan) -> PlanPricing? {
        switch plan {
        case .free:
            return nil
        case .standardMonthly:
            return monthly
        case .standardAnnual:
            return annual
        case .lifetime:
            return lifetime
        case .premiumAnnual:
            // Legacy tester plan. Decode as paid Annual pricing if an old store still has it.
            return annual
        }
    }

    static func monthlyEquivalentCents(annualCents: Int) -> Int {
        annualCents / monthsPerYear
    }

    static func rescueMonthlyCents(listMonthlyCents: Int) -> Int {
        (listMonthlyCents * rescuePayPercent) / 100
    }

    static func rescueAnnualCentsFromMonthly(listMonthlyCents: Int) -> Int {
        rescueMonthlyCents(listMonthlyCents: listMonthlyCents) * monthsPerYear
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

    /// App Store products the paywall can sell.
    static var storeProductIDs: [String] {
        [monthly.listProductID, annual.listProductID, annual.rescueProductID, lifetime.listProductID]
    }

    static func planAndOffer(forProductID id: String) -> (EntitlementState.Plan, EntitlementState.Offer)? {
        switch id {
        case monthly.listProductID:
            return (.standardMonthly, .listPrice)
        case annual.listProductID:
            return (.standardAnnual, .listPrice)
        case annual.rescueProductID:
            return (.standardAnnual, .rescue)
        case lifetime.listProductID:
            return (.lifetime, .listPrice)
        default:
            return nil
        }
    }

    private static func formatUSD(cents: Int) -> String {
        CurrencyMath.formatUSD(cents: cents, includeCents: cents % 100 != 0)
    }
}
