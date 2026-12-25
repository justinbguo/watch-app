import SwiftUI

struct MoveToCollectionSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss

    let item: WishlistItem
    var onMoved: () -> Void

    @State private var purchasePrice = ""
    @State private var hasBox = false
    @State private var hasPapers = false
    @State private var purchaseDate = Date()
    @State private var errorMessage: String?

    var body: some View {
        // No NavigationStack here: nested under a pushed page, it pops the outer stack.
        EditTray(
            title: "Move to Collection",
            saveTitle: "Move to Collection",
            titleID: "move-title",
            closeID: "move-close",
            saveID: "move-confirm",
            onClose: close,
            onSave: confirm
        ) {
            Text("Confirm the purchase details. This removes the \(item.displayName) from your wishlist.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            TrayField(
                title: "Purchase price",
                text: $purchasePrice,
                keyboard: .decimalPad,
                usesMono: true,
                accessibilityID: "move-purchase-price"
            )
            TrayDateField(title: "Purchase date", date: $purchaseDate, accessibilityID: "move-purchase-date")
            TrayBoxAndPapers(hasBox: $hasBox, hasPapers: $hasPapers, idPrefix: "move")
            if let errorMessage {
                TrayError(message: errorMessage, accessibilityID: "move-error")
            }
        }
        .onAppear {
            if purchasePrice.isEmpty, let cents = item.estimatedPriceCents {
                purchasePrice = CurrencyMath.fieldText(cents: cents)
            }
        }
    }

    private func confirm() {
        errorMessage = nil
        guard appState.canAddWatch else {
            close()
            appState.presentPaywall(.featureGate)
            return
        }
        let confirmation = MoveToCollectionDraft(
            costCents: CurrencyMath.cents(fromDollarString: purchasePrice) ?? item.estimatedPriceCents,
            hasBox: hasBox,
            hasPapers: hasPapers,
            monthBought: purchaseDate,
            personalNotes: item.notes
        )
        do {
            try appState.moveWishlistItemToCollection(id: item.id, confirmation: confirmation)
            close()
            onMoved()
        } catch LocalStoreError.watchLimitReached {
            close()
            appState.presentPaywall(.featureGate)
        } catch {
            errorMessage = "Could not move this watch into your collection."
        }
    }

    private func close() {
        WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
    }
}
