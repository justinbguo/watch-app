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
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: AppTheme.Space.sm) {
                Text("Move to Collection")
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("move-title")
                Spacer(minLength: AppTheme.Space.sm)
                CloseIconButton(accessibilityID: "move-close") { close() }
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.sm)
            .padding(.bottom, AppTheme.Space.xs)

            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Space.md) {
                    HStack(spacing: Tokens.Space.md) {
                        WatchArtworkView(item: item, size: AppTheme.Layout.moveWatchArtwork, presentation: .plain)
                        VStack(alignment: .leading, spacing: Tokens.Space.xxs) {
                            Text(item.brand ?? item.displayName)
                                .font(Tokens.Typography.headline)
                                .tracking(Tokens.Tracking.headline)
                            Text(WatchNameFormatting.displayModel(brand: item.brand, model: item.model))
                                .font(Tokens.Typography.callout)
                                .foregroundStyle(Tokens.Color.textSecondary)
                            if let reference = item.reference, !reference.isEmpty {
                                Text(reference)
                                    .font(Tokens.Typography.mono(size: 12, weight: .medium))
                                    .monospacedDigit()
                                    .tracking(Tokens.Tracking.numeric)
                                    .foregroundStyle(Tokens.Color.textSecondary)
                            }
                            SampleDataBadge()
                        }
                    }

                    Text("Confirm the purchase details. This removes the watch from your wishlist.")
                        .font(Tokens.Typography.callout)
                        .foregroundStyle(Tokens.Color.textSecondary)

                    LabeledField(
                        title: "Purchase price",
                        text: $purchasePrice,
                        keyboard: .decimalPad,
                        accessibilityID: "move-purchase-price"
                    )

                    DatePicker("Purchase date", selection: $purchaseDate, displayedComponents: .date)
                        .accessibilityIdentifier("move-purchase-date")

                    Toggle("Box", isOn: $hasBox)
                        .accessibilityIdentifier("move-box")
                    Toggle("Papers", isOn: $hasPapers)
                        .accessibilityIdentifier("move-papers")

                    if let errorMessage {
                        Text(errorMessage)
                            .font(Tokens.Typography.caption)
                            .foregroundStyle(Tokens.Color.negative)
                    }

                    PrimaryButton(title: "Move to Collection", accessibilityID: "move-confirm", action: confirm)
                }
                .padding(Tokens.Space.md)
            }
            .scrollIndicators(.hidden)
        }
        .watchScreenBackground()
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
