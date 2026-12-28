import Foundation
import StoreKit

/// StoreKit 2 implementation of `PurchaseServing`. Product IDs come from `PricingCatalog`.
final class StoreKitPurchaseService: PurchaseServing, @unchecked Sendable {
    private var productsByID: [String: Product] = [:]
    private var updatesTask: Task<Void, Never>?

    deinit {
        updatesTask?.cancel()
    }

    func loadProducts() async throws {
        let products = try await Product.products(for: Set(PricingCatalog.storeProductIDs))
        productsByID = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
        if productsByID.isEmpty {
            throw PurchaseError.productUnavailable
        }
    }

    func purchase(productID: String) async throws -> PurchaseOutcome {
        if productsByID[productID] == nil {
            try await loadProducts()
        }
        guard let product = productsByID[productID] else {
            throw PurchaseError.productUnavailable
        }
        let result = try await product.purchase()
        switch result {
        case .success(let verification):
            let transaction = try Self.verified(verification)
            await transaction.finish()
            return .purchased(Self.purchase(from: transaction))
        case .userCancelled:
            return .cancelled
        case .pending:
            return .pending
        @unknown default:
            throw PurchaseError.failed("The App Store returned an unknown purchase result.")
        }
    }

    func restore() async throws -> [VerifiedPurchase] {
        try await AppStore.sync()
        let restored = await currentEntitlements()
        if restored.isEmpty {
            throw PurchaseError.nothingToRestore
        }
        return restored
    }

    func currentEntitlements() async -> [VerifiedPurchase] {
        var purchases: [VerifiedPurchase] = []
        for await result in Transaction.currentEntitlements {
            guard let transaction = try? Self.verified(result) else { continue }
            guard PricingCatalog.planAndOffer(forProductID: transaction.productID) != nil else { continue }
            purchases.append(Self.purchase(from: transaction))
        }
        return purchases
    }

    func listenForUpdates(_ handler: @escaping @Sendable ([VerifiedPurchase]) -> Void) {
        updatesTask?.cancel()
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                guard let self else { return }
                if let transaction = try? Self.verified(result) {
                    await transaction.finish()
                }
                let current = await self.currentEntitlements()
                handler(current)
            }
        }
    }

    private static func verified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw PurchaseError.unverified
        case .verified(let value):
            return value
        }
    }

    private static func isIntroductoryTrial(_ transaction: Transaction) -> Bool {
        if #available(iOS 17.2, macOS 14.2, *) {
            return transaction.offer?.type == .introductory
        }
        return false
    }

    private static func purchase(from transaction: Transaction) -> VerifiedPurchase {
        VerifiedPurchase(
            productID: transaction.productID,
            isTrial: Self.isIntroductoryTrial(transaction),
            expirationDate: transaction.expirationDate,
            originalTransactionID: String(transaction.originalID)
        )
    }
}
