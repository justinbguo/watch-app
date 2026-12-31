import Foundation

/// Maps Superwall / Postgres entitlement rows and StoreKit purchases onto the
/// local `EntitlementState` the UI already reads.
enum EntitlementMapping {
    static func plan(fromServer raw: String) -> EntitlementState.Plan {
        switch raw {
        case "standard_monthly", "standardMonthly":
            return .standardMonthly
        case "standard_annual", "standardAnnual":
            return .standardAnnual
        case "lifetime":
            return .lifetime
        case "premium_annual", "premiumAnnual":
            return .premiumAnnual
        default:
            return .free
        }
    }

    static func offer(fromServer raw: String) -> EntitlementState.Offer {
        raw == "rescue" ? .rescue : .listPrice
    }

    static func status(fromServer raw: String) -> EntitlementState.Status {
        EntitlementState.Status(rawValue: raw) ?? .expired
    }

    static func state(
        from summary: RemoteEntitlementSummary,
        preserving local: EntitlementState,
        now: Date = Date()
    ) -> EntitlementState {
        let plan = plan(fromServer: summary.plan)
        let offer = offer(fromServer: summary.offer)
        let status = status(fromServer: summary.status)
        var next = EntitlementState(
            plan: plan,
            status: status,
            trialEndsAt: summary.trialEndsAt,
            lastPurchasedPlan: local.lastPurchasedPlan,
            offer: plan == .free ? .listPrice : offer,
            lastPurchasedOffer: local.lastPurchasedOffer,
            expiresAt: summary.expiresAt,
            updatedAt: now
        )
        if next.grantsPaidAccess {
            next.lastPurchasedPlan = plan
            next.lastPurchasedOffer = next.offer
        }
        return next
    }

    static func state(
        from purchase: VerifiedPurchase,
        preserving local: EntitlementState,
        now: Date = Date()
    ) -> EntitlementState? {
        guard let mapped = PricingCatalog.planAndOffer(forProductID: purchase.productID) else {
            return nil
        }
        var next = local
        next.plan = mapped.0
        next.offer = mapped.1
        next.lastPurchasedPlan = mapped.0
        next.lastPurchasedOffer = mapped.1
        next.expiresAt = purchase.expirationDate
        next.updatedAt = now
        if purchase.isTrial {
            next.status = .trialing
            next.trialEndsAt = purchase.expirationDate
                ?? Calendar.current.date(byAdding: .day, value: EntitlementState.trialLengthDays, to: now)
        } else {
            next.status = .active
            next.trialEndsAt = nil
        }
        return next
    }

    /// Prefer a still-valid StoreKit purchase when the server has not recorded it yet.
    static func bestPurchase(_ purchases: [VerifiedPurchase], now: Date = Date()) -> VerifiedPurchase? {
        purchases
            .filter { purchase in
                guard PricingCatalog.planAndOffer(forProductID: purchase.productID) != nil else { return false }
                if let expiration = purchase.expirationDate { return expiration > now }
                return true
            }
            .sorted { lhs, rhs in
                rank(lhs.productID) > rank(rhs.productID)
            }
            .first
    }

    private static func rank(_ productID: String) -> Int {
        switch PricingCatalog.planAndOffer(forProductID: productID)?.0 {
        case .lifetime: return 4
        case .premiumAnnual: return 3
        case .standardAnnual: return 2
        case .standardMonthly: return 1
        default: return 0
        }
    }
}
