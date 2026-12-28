import Foundation

/// A verified App Store subscription the purchase layer can apply locally
/// while Superwall webhooks catch up on the server.
struct VerifiedPurchase: Equatable, Sendable {
    var productID: String
    var isTrial: Bool
    var expirationDate: Date?
    var originalTransactionID: String
}

enum PurchaseOutcome: Equatable, Sendable {
    case purchased(VerifiedPurchase)
    case cancelled
    case pending
}

enum PurchaseError: Error, Equatable, LocalizedError {
    case productUnavailable
    case unverified
    case nothingToRestore
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .productUnavailable:
            return "This plan is not available from the App Store right now. Try again in a moment."
        case .unverified:
            return "The App Store could not verify this purchase. Try Restore Purchases."
        case .nothingToRestore:
            return "No purchases to restore for this Apple ID."
        case .failed(let message):
            return message
        }
    }
}

/// StoreKit 2 purchase and restore. Superwall (or a test stub) can wrap this
/// without rewriting paywall or entitlement logic.
protocol PurchaseServing: AnyObject, Sendable {
    func loadProducts() async throws
    func purchase(productID: String) async throws -> PurchaseOutcome
    func restore() async throws -> [VerifiedPurchase]
    func currentEntitlements() async -> [VerifiedPurchase]
    func listenForUpdates(_ handler: @escaping @Sendable ([VerifiedPurchase]) -> Void)
}

/// Superwall can present a remote paywall later. The local Paywall and Rescue
/// screens stay the default presenter and call the same purchase methods.
protocol PaywallPresenting: AnyObject {
    func shouldPresentRemotePaywall(for placement: PaywallPlacement) -> Bool
}

final class LocalPaywallPresenter: PaywallPresenting {
    func shouldPresentRemotePaywall(for placement: PaywallPlacement) -> Bool {
        false
    }
}
