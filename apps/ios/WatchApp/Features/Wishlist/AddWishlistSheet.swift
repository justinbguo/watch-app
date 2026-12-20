import SwiftUI

struct AddWishlistSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var existing: WishlistItem?

    @State private var brand = ""
    @State private var model = ""
    @State private var reference = ""
    @State private var targetPrice = ""
    @State private var notes = ""
    @State private var artworkStyle: WatchArtworkStyle = .generic
    @State private var catalogID: String?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Space.md) {
                    if existing == nil {
                        OverlineLabel(text: "Sample catalog")
                        ForEach(SampleWatchCatalog.all) { sample in
                            Button {
                                Haptics.selection()
                                apply(sample)
                            } label: {
                                HStack(spacing: Tokens.Space.sm) {
                                    WatchArtworkView(sample: sample, size: 44)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(sample.displayName)
                                            .font(Tokens.Typography.headline)
                                            .foregroundStyle(Tokens.Color.textPrimary)
                                        Text(sample.referenceNumber)
                                            .font(Tokens.Typography.caption.monospacedDigit())
                                            .foregroundStyle(Tokens.Color.textSecondary)
                                    }
                                    Spacer()
                                    MoneyText(cents: sample.estimatedMarketValueCents, font: Tokens.Typography.moneyCaption)
                                }
                                .padding(Tokens.Space.sm)
                                .background(Tokens.Color.surface)
                                .overlay(
                                    RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                                        .stroke(
                                            catalogID == sample.id ? Tokens.Color.accent : Tokens.Color.stroke,
                                            lineWidth: Tokens.Stroke.hairline
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("wishlist-catalog-\(sample.id)")
                        }
                    }

                    OverlineLabel(text: existing == nil ? "Or enter your own" : "Details")
                    LabeledField(title: "Brand", text: $brand, accessibilityID: "wishlist-brand")
                    LabeledField(title: "Model", text: $model, accessibilityID: "wishlist-model")
                    LabeledField(title: "Reference", text: $reference, accessibilityID: "wishlist-reference")
                    LabeledField(title: "Target price", text: $targetPrice, keyboard: .decimalPad, accessibilityID: "wishlist-price")

                    VStack(alignment: .leading, spacing: Tokens.Space.xxs) {
                        Text("Notes")
                            .font(Tokens.Typography.caption)
                            .foregroundStyle(Tokens.Color.textSecondary)
                        TextEditor(text: $notes)
                            .font(Tokens.Typography.body)
                            .frame(minHeight: 88)
                            .padding(Tokens.Space.xs)
                            .background(Tokens.Color.surfaceSecondary)
                            .overlay(
                                RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                                    .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
                            )
                            .accessibilityIdentifier("wishlist-notes")
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(Tokens.Typography.caption)
                            .foregroundStyle(Tokens.Color.negative)
                    }

                    PrimaryButton(
                        title: existing == nil ? "Add to wishlist" : "Save changes",
                        accessibilityID: existing == nil ? "wishlist-save" : "wishlist-edit-save",
                        action: save
                    )
                }
                .padding(Tokens.Space.md)
            }
            .watchScreenBackground()
            .navigationTitle(existing == nil ? "Add Wishlist Item" : "Edit Wishlist Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onAppear(perform: populate)
        }
    }

    private func populate() {
        guard let existing else { return }
        brand = existing.brand ?? ""
        model = existing.model ?? ""
        reference = existing.reference ?? ""
        if let cents = existing.estimatedPriceCents {
            targetPrice = String(cents / 100)
        }
        notes = existing.notes ?? ""
        artworkStyle = existing.artworkStyle
    }

    private func apply(_ sample: SampleWatchReference) {
        catalogID = sample.id
        brand = sample.brand
        model = sample.model
        reference = sample.referenceNumber
        targetPrice = String(sample.estimatedMarketValueCents / 100)
        artworkStyle = sample.artworkStyle
    }

    private func save() {
        errorMessage = nil
        let trimmedBrand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBrand.isEmpty, !trimmedModel.isEmpty else {
            errorMessage = "Brand and model are required."
            return
        }
        let price = CurrencyMath.cents(fromDollarString: targetPrice)
        do {
            if var existing {
                existing.brand = trimmedBrand
                existing.model = trimmedModel
                existing.reference = reference.trimmingCharacters(in: .whitespacesAndNewlines)
                existing.estimatedPriceCents = price
                existing.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notes
                existing.artworkStyle = artworkStyle
                try appState.updateWishlistItem(existing)
            } else {
                let draft = WishlistDraft(
                    brand: trimmedBrand,
                    model: trimmedModel,
                    reference: reference.trimmingCharacters(in: .whitespacesAndNewlines),
                    estimatedPriceCents: price,
                    notes: notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notes,
                    artworkStyle: artworkStyle,
                    catalogID: catalogID
                )
                try appState.addWishlistItem(draft)
            }
            dismiss()
        } catch {
            errorMessage = "Could not save this wishlist item."
        }
    }
}
