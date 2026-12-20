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
    var updatedAt: Date

    enum Plan: String, Codable, Hashable, CaseIterable {
        case free
        case standardAnnual
        case premiumAnnual

        var displayName: String {
            switch self {
            case .free: return "Free"
            case .standardAnnual: return "Standard"
            case .premiumAnnual: return "Premium"
            }
        }

        var annualPriceCents: Int {
            switch self {
            case .free: return 0
            case .standardAnnual: return 12_000
            case .premiumAnnual: return 36_000
            }
        }

        var watchLimit: Int? {
            switch self {
            case .free: return 3
            case .standardAnnual: return 10
            case .premiumAnnual: return nil
            }
        }

        var productID: String? {
            switch self {
            case .free: return nil
            case .standardAnnual: return "watchapp.standard.annual"
            case .premiumAnnual: return "watchapp.premium.annual"
            }
        }
    }

    enum Status: String, Codable, Hashable {
        case active
        case trialing
        case expired
        case canceled
    }

    static let trialLengthDays = 7

    static func free(now: Date = Date()) -> EntitlementState {
        EntitlementState(
            plan: .free,
            status: .active,
            trialEndsAt: nil,
            lastPurchasedPlan: nil,
            updatedAt: now
        )
    }

    var watchLimit: Int? { plan.watchLimit }

    func canAddWatch(currentCount: Int) -> Bool {
        guard status == .active || status == .trialing else {
            return EntitlementState.free().canAddWatch(currentCount: currentCount)
        }
        guard let limit = watchLimit else { return true }
        return currentCount < limit
    }

    func asEntitlement(userID: UUID) -> Entitlement {
        let tier: Entitlement.Tier
        switch plan {
        case .free: tier = .free
        case .standardAnnual: tier = .standard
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
            productID: plan.productID,
            expiresAt: trialEndsAt,
            source: "local",
            updatedAt: updatedAt
        )
    }

    mutating func startTrial(plan: Plan, now: Date = Date()) {
        guard plan != .free else { return }
        self.plan = plan
        self.status = .trialing
        self.trialEndsAt = Calendar.current.date(byAdding: .day, value: Self.trialLengthDays, to: now)
        self.lastPurchasedPlan = plan
        self.updatedAt = now
    }

    mutating func restorePurchases(now: Date = Date()) {
        guard let restored = lastPurchasedPlan, restored != .free else { return }
        plan = restored
        status = trialEndsAt.map { $0 > now } == true ? .trialing : .active
        updatedAt = now
    }

    mutating func continueFree(now: Date = Date()) {
        plan = .free
        status = .active
        trialEndsAt = nil
        updatedAt = now
    }
}
