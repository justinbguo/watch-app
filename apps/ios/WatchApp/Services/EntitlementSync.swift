import Foundation

protocol EntitlementRemote: Sendable {
    func fetchEntitlementSummary() async throws -> RemoteEntitlementSummary
}

extension SupabaseHTTPClient: EntitlementRemote {}

/// Reads `GET /functions/v1/me-entitlements`. The Keychain session on
/// `SupabaseHTTPClient` authenticates the call. Failures leave the cached plan.
@MainActor
final class EntitlementSync {
    enum Outcome: Equatable {
        case refreshed
        case offline
        case skipped
    }

    private let remote: EntitlementRemote?
    private let purchases: PurchaseServing
    private let apply: (EntitlementState) -> Void
    private let current: () -> EntitlementState
    var onEvent: ((String, [String: String]) -> Void)?
    var onChange: (() -> Void)?

    init(
        remote: EntitlementRemote?,
        purchases: PurchaseServing,
        current: @escaping () -> EntitlementState,
        apply: @escaping (EntitlementState) -> Void
    ) {
        self.remote = remote
        self.purchases = purchases
        self.current = current
        self.apply = apply
    }

    @discardableResult
    func refresh(now: Date = Date()) async -> Outcome {
        let local = current()
        let storePurchases = await purchases.currentEntitlements()
        guard let remote else {
            applyStoreKitIfNeeded(storePurchases, local: local, now: now)
            return .skipped
        }
        do {
            let summary = try await remote.fetchEntitlementSummary()
            var next = EntitlementMapping.state(from: summary, preserving: local, now: now)
            if !next.grantsPaidAccess,
               let purchase = EntitlementMapping.bestPurchase(storePurchases, now: now),
               let pending = EntitlementMapping.state(from: purchase, preserving: next, now: now) {
                next = pending
            }
            apply(next)
            onChange?()
            onEvent?("entitlement_refreshed", [
                "plan": next.plan.rawValue,
                "status": next.status.rawValue,
                "source": summary.source ?? "server"
            ])
            return .refreshed
        } catch {
            applyStoreKitIfNeeded(storePurchases, local: local, now: now)
            onEvent?("entitlement_refresh_failed", ["reason": "offline"])
            return .offline
        }
    }

    private func applyStoreKitIfNeeded(
        _ purchases: [VerifiedPurchase],
        local: EntitlementState,
        now: Date
    ) {
        guard !local.grantsPaidAccess,
              let purchase = EntitlementMapping.bestPurchase(purchases, now: now),
              let pending = EntitlementMapping.state(from: purchase, preserving: local, now: now)
        else { return }
        apply(pending)
        onChange?()
    }
}
