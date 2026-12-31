import Foundation

struct Entitlement: Codable, Hashable {
    var userID: UUID
    var tier: Tier
    var status: Status
    var productID: String?
    var expiresAt: Date?
    var source: String
    var updatedAt: Date

    enum Tier: String, Codable, Hashable {
        case free
        case standard
        case premium
    }

    enum Status: String, Codable, Hashable {
        case active
        case trialing
        case expired
        case canceled
    }

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case tier
        case status
        case productID = "product_id"
        case expiresAt = "expires_at"
        case source
        case updatedAt = "updated_at"
    }

    static func stub(userID: UUID) -> Entitlement {
        Entitlement(
            userID: userID,
            tier: .free,
            status: .active,
            productID: nil,
            expiresAt: nil,
            source: "system",
            updatedAt: Date()
        )
    }
}

/// Server-shaped entitlement used by the local-first client.
struct EntitlementState: Codable, Hashable {
    var plan: Plan
    var status: Status
    var trialEndsAt: Date?
    var lastPurchasedPlan: Plan?
    var offer: Offer
    var lastPurchasedOffer: Offer?
    var expiresAt: Date?
    var updatedAt: Date

    enum Plan: String, Codable, Hashable, CaseIterable {
        case free
        case standardMonthly
        case standardAnnual
        case lifetime
        case premiumAnnual

        var displayName: String {
            switch self {
            case .free: return "Free"
            case .standardMonthly: return "Monthly"
            case .standardAnnual: return "Annual"
            case .lifetime: return "Lifetime"
            case .premiumAnnual: return "Premium"
            }
        }

        var profilePlanLabel: String {
            switch self {
            case .free: return "Free plan · up to 10 watches"
            case .standardMonthly: return "Monthly plan"
            case .standardAnnual: return "Annual plan"
            case .lifetime: return "Lifetime plan"
            case .premiumAnnual: return "Premium plan"
            }
        }

        var annualPriceCents: Int {
            PricingCatalog.pricing(for: self)?.list.billedCents ?? 0
        }

        var watchLimit: Int? {
            switch self {
            case .free: return 10
            case .standardMonthly, .standardAnnual, .lifetime, .premiumAnnual: return nil
            }
        }

        var productID: String? {
            PricingCatalog.productID(for: self, offer: .listPrice)
        }
    }

    enum Offer: String, Codable, Hashable {
        case listPrice
        case rescue
    }

    enum Status: String, Codable, Hashable {
        case active
        case trialing
        case expired
        case canceled
    }

    enum CodingKeys: String, CodingKey {
        case plan
        case status
        case trialEndsAt
        case lastPurchasedPlan
        case offer
        case lastPurchasedOffer
        case expiresAt
        case updatedAt
    }

    static let trialLengthDays = 7

    init(
        plan: Plan,
        status: Status,
        trialEndsAt: Date?,
        lastPurchasedPlan: Plan?,
        offer: Offer = .listPrice,
        lastPurchasedOffer: Offer? = nil,
        expiresAt: Date? = nil,
        updatedAt: Date
    ) {
        self.plan = plan
        self.status = status
        self.trialEndsAt = trialEndsAt
        self.lastPurchasedPlan = lastPurchasedPlan
        self.offer = offer
        self.lastPurchasedOffer = lastPurchasedOffer
        self.expiresAt = expiresAt
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        plan = try container.decode(Plan.self, forKey: .plan)
        status = try container.decode(Status.self, forKey: .status)
        trialEndsAt = try container.decodeIfPresent(Date.self, forKey: .trialEndsAt)
        lastPurchasedPlan = try container.decodeIfPresent(Plan.self, forKey: .lastPurchasedPlan)
        offer = try container.decodeIfPresent(Offer.self, forKey: .offer) ?? .listPrice
        lastPurchasedOffer = try container.decodeIfPresent(Offer.self, forKey: .lastPurchasedOffer)
        expiresAt = try container.decodeIfPresent(Date.self, forKey: .expiresAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }

    static func free(now: Date = Date()) -> EntitlementState {
        EntitlementState(
            plan: .free,
            status: .active,
            trialEndsAt: nil,
            lastPurchasedPlan: nil,
            offer: .listPrice,
            lastPurchasedOffer: nil,
            expiresAt: nil,
            updatedAt: now
        )
    }

    var watchLimit: Int? { plan.watchLimit }

    /// Paid access includes a canceled plan that is still inside `expiresAt`.
    var grantsPaidAccess: Bool {
        guard plan != .free else { return false }
        switch status {
        case .active, .trialing:
            if let expiresAt { return expiresAt > Date() }
            return true
        case .canceled:
            if let expiresAt { return expiresAt > Date() }
            if let trialEndsAt { return trialEndsAt > Date() }
            return false
        case .expired:
            return false
        }
    }

    var isRescueOffer: Bool {
        plan != .free && offer == .rescue
    }

    var membershipCopy: String {
        switch plan {
        case .free:
            return "Free plan · up to 10 watches"
        case .standardMonthly, .standardAnnual, .lifetime, .premiumAnnual:
            guard let pricing = PricingCatalog.pricing(for: plan) else {
                return plan.profilePlanLabel
            }
            let priced = pricing.offerPricing(offer)
            let name = offer == .rescue ? "\(plan.profilePlanLabel) rescue" : plan.profilePlanLabel
            let limit = pricing.watchLimitCopy.lowercased()
            if pricing.period == .lifetime {
                return "\(name) · \(priced.annualDisplay) · \(limit)"
            }
            if pricing.period == .monthly {
                return "\(name) · \(priced.monthlyDisplay) · billed monthly · \(limit)"
            }
            return "\(name) · \(priced.monthlyDisplay) · billed \(priced.annualDisplay) · \(limit)"
        }
    }

    func canAddWatch(currentCount: Int) -> Bool {
        if grantsPaidAccess { return true }
        return currentCount < (EntitlementState.Plan.free.watchLimit ?? 10)
    }

    func asEntitlement(userID: UUID) -> Entitlement {
        let tier: Entitlement.Tier
        switch plan {
        case .free: tier = .free
        case .standardMonthly, .standardAnnual, .lifetime: tier = .standard
        case .premiumAnnual: tier = .premium
        }
        let mappedStatus: Entitlement.Status
        switch status {
        case .active: mappedStatus = .active
        case .trialing: mappedStatus = .trialing
        case .expired: mappedStatus = .expired
        case .canceled: mappedStatus = .canceled
        }
        return Entitlement(
            userID: userID,
            tier: tier,
            status: mappedStatus,
            productID: PricingCatalog.productID(for: plan, offer: offer),
            expiresAt: expiresAt ?? trialEndsAt,
            source: "local",
            updatedAt: updatedAt
        )
    }

    mutating func startTrial(plan: Plan, offer: Offer = .listPrice, now: Date = Date()) {
        guard plan != .free else { return }
        self.plan = plan
        self.offer = offer
        if plan == .standardAnnual {
            self.status = .trialing
            self.trialEndsAt = Calendar.current.date(byAdding: .day, value: Self.trialLengthDays, to: now)
            self.expiresAt = self.trialEndsAt
        } else {
            self.status = .active
            self.trialEndsAt = nil
            self.expiresAt = plan == .lifetime ? nil : Calendar.current.date(byAdding: .month, value: 1, to: now)
        }
        self.lastPurchasedPlan = plan
        self.lastPurchasedOffer = offer
        self.updatedAt = now
    }

    mutating func restorePurchases(now: Date = Date()) {
        guard let restored = lastPurchasedPlan, restored != .free else { return }
        plan = restored
        offer = lastPurchasedOffer ?? .listPrice
        status = trialEndsAt.map { $0 > now } == true ? .trialing : .active
        expiresAt = expiresAt ?? trialEndsAt
        updatedAt = now
    }

    mutating func continueFree(now: Date = Date()) {
        plan = .free
        offer = .listPrice
        status = .active
        trialEndsAt = nil
        expiresAt = nil
        updatedAt = now
    }
}
