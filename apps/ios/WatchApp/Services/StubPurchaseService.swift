import Foundation

/// In-memory StoreKit stand-in for unit tests and `-UITestMode`.
final class StubPurchaseService: PurchaseServing, @unchecked Sendable {
    var productsAvailable = true
    var purchaseResult: PurchaseOutcome?
    var purchaseError: PurchaseError?
    var restoreError: PurchaseError?
    private(set) var purchasedProductIDs: [String] = []
    private var entitlements: [VerifiedPurchase] = []
    private var updateHandler: (@Sendable ([VerifiedPurchase]) -> Void)?

    func loadProducts() async throws {
        if !productsAvailable {
            throw PurchaseError.productUnavailable
        }
    }

    func purchase(productID: String) async throws -> PurchaseOutcome {
        try await loadProducts()
        if LaunchConfiguration.delaysTestPurchase {
            try await Task.sleep(nanoseconds: 5_000_000_000)
        }
        if let purchaseError { throw purchaseError }
        if let purchaseResult { return purchaseResult }
        guard let mapped = PricingCatalog.planAndOffer(forProductID: productID) else {
            throw PurchaseError.productUnavailable
        }
        let isLifetime = mapped.0 == .lifetime
        let isAnnual = mapped.0 == .standardAnnual
        let purchase = VerifiedPurchase(
            productID: productID,
            isTrial: isAnnual,
            expirationDate: isLifetime ? nil : Calendar.current.date(
                byAdding: isAnnual ? .day : .month,
                value: isAnnual ? EntitlementState.trialLengthDays : 1,
                to: Date()
            ),
            originalTransactionID: "stub-\(productID)"
        )
        purchasedProductIDs.append(productID)
        entitlements = [purchase]
        return .purchased(purchase)
    }

    func restore() async throws -> [VerifiedPurchase] {
        if let restoreError { throw restoreError }
        if entitlements.isEmpty {
            throw PurchaseError.nothingToRestore
        }
        return entitlements
    }

    func currentEntitlements() async -> [VerifiedPurchase] {
        entitlements
    }

    func listenForUpdates(_ handler: @escaping @Sendable ([VerifiedPurchase]) -> Void) {
        updateHandler = handler
    }

    func seed(_ purchases: [VerifiedPurchase]) {
        entitlements = purchases
        updateHandler?(purchases)
    }
}
