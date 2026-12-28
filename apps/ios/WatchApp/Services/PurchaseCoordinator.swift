import Foundation

enum PurchaseFlowResult: Equatable {
    case entitled
    case cancelled
    case pending
    case failed(String)
}

/// Owns purchase, restore, and entitlement refresh. Paywall CTAs call this;
/// Superwall can call the same methods later.
@MainActor
final class PurchaseCoordinator {
    let purchases: PurchaseServing
    let entitlements: EntitlementSync
    let presenter: PaywallPresenting
    private let applyPurchase: (VerifiedPurchase) -> Void
    private let current: () -> EntitlementState
    var onEvent: ((String, [String: String]) -> Void)?

    init(
        purchases: PurchaseServing,
        entitlements: EntitlementSync,
        presenter: PaywallPresenting = LocalPaywallPresenter(),
        current: @escaping () -> EntitlementState,
        applyPurchase: @escaping (VerifiedPurchase) -> Void
    ) {
        self.purchases = purchases
        self.entitlements = entitlements
        self.presenter = presenter
        self.current = current
        self.applyPurchase = applyPurchase
    }

    static func makeDefault(
        service: SupabaseService,
        authManager: AuthManager
    ) -> PurchaseCoordinator {
        let usesStub = LaunchConfiguration.isUITestMode || NSClassFromString("XCTestCase") != nil
        let purchases: PurchaseServing = usesStub
            ? StubPurchaseService()
            : StoreKitPurchaseService()
        return PurchaseCoordinator(
            purchases: purchases,
            entitlements: EntitlementSync(
                remote: usesStub ? nil : authManager.client,
                purchases: purchases,
                current: { service.loadSnapshot().entitlementState },
                apply: { state in
                    service.applyEntitlementState(state)
                }
            ),
            current: { service.loadSnapshot().entitlementState },
            applyPurchase: { purchase in
                guard let next = EntitlementMapping.state(
                    from: purchase,
                    preserving: service.loadSnapshot().entitlementState
                ) else { return }
                service.applyEntitlementState(next)
            }
        )
    }

    func start() {
        purchases.listenForUpdates { [weak self] _ in
            Task { @MainActor in
                await self?.entitlements.refresh()
            }
        }
        Task {
            try? await purchases.loadProducts()
            await entitlements.refresh()
        }
    }

    func purchase(plan: EntitlementState.Plan, offer: EntitlementState.Offer) async -> PurchaseFlowResult {
        guard let productID = PricingCatalog.productID(for: plan, offer: offer) else {
            return .failed(PurchaseError.productUnavailable.localizedDescription)
        }
        onEvent?("purchase_started", ["plan": plan.rawValue, "offer": offer.rawValue, "product_id": productID])
        do {
            switch try await purchases.purchase(productID: productID) {
            case .cancelled:
                onEvent?("purchase_cancelled", ["product_id": productID])
                return .cancelled
            case .pending:
                onEvent?("purchase_pending", ["product_id": productID])
                return .pending
            case .purchased(let purchase):
                applyPurchase(purchase)
                await entitlements.refresh()
                onEvent?("purchase_succeeded", [
                    "plan": plan.rawValue,
                    "offer": offer.rawValue,
                    "product_id": productID
                ])
                return current().grantsPaidAccess ? .entitled : .failed(
                    "The purchase finished, but Pro access is not active yet. Try Restore Purchases."
                )
            }
        } catch {
            let message = (error as? LocalizedError)?.errorDescription
                ?? "The App Store could not complete this purchase. Try again."
            onEvent?("purchase_failed", ["product_id": productID])
            return .failed(message)
        }
    }

    func restore() async -> PurchaseFlowResult {
        onEvent?("restore_started", [:])
        do {
            let restored = try await purchases.restore()
            if let purchase = EntitlementMapping.bestPurchase(restored) {
                applyPurchase(purchase)
            }
            await entitlements.refresh()
            if current().grantsPaidAccess {
                onEvent?("restore_succeeded", ["plan": current().plan.rawValue])
                return .entitled
            }
            return .failed(PurchaseError.nothingToRestore.localizedDescription)
        } catch {
            await entitlements.refresh()
            if current().grantsPaidAccess {
                onEvent?("restore_succeeded", ["plan": current().plan.rawValue])
                return .entitled
            }
            let message = (error as? LocalizedError)?.errorDescription
                ?? PurchaseError.nothingToRestore.localizedDescription
            onEvent?("restore_failed", [:])
            return .failed(message)
        }
    }
}
