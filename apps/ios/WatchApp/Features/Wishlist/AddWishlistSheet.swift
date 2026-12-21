import SwiftUI

struct AddWishlistSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var existing: WishlistItem?

    @State private var step: WishlistAddFlow.Step = .catalog
    @State private var query = ""
    @State private var selectedSample: SampleWatchReference?
    @State private var brand = ""
    @State private var model = ""
    @State private var reference = ""
    @State private var targetPrice = ""
    @State private var notes = ""
    @State private var artworkStyle: WatchArtworkStyle = .generic
    @State private var catalogID: String?
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if WishlistAddFlow.showsCatalogPicker(for: step, isEditing: existing != nil) {
                WatchCatalogBrowser(
                    query: $query,
                    searchAccessibilityID: "wishlist-catalog-search",
                    cameraAccessibilityID: "wishlist-catalog-camera",
                    dismissAccessibilityID: "wishlist-close",
                    customTitle: "Add custom watch",
                    customAccessibilityID: "wishlist-add-custom",
                    catalogRowPrefix: "wishlist-catalog-",
                    onSelectReference: selectCatalogSample,
                    onCustom: {
                        step = WishlistAddFlow.stepAfterChoosingCustom()
                        selectedSample = nil
                        catalogID = nil
                        brand = ""
                        model = ""
                        reference = ""
                        targetPrice = ""
                        notes = ""
                        artworkStyle = .generic
                    },
                    onPhoto: { data in
                        let result = PlaceholderWatchIdentifier.identify(sampleID: nil, photoData: data)
                        if let catalogID = result.catalogID, let sample = WatchCatalog.reference(id: catalogID) {
                            selectCatalogSample(sample)
                        } else {
                            step = WishlistAddFlow.stepAfterChoosingCustom()
                        }
                    },
                    onDismiss: { dismiss() }
                )
                .accessibilityIdentifier("wishlist-catalog-picker")
            } else {
                detailsForm(
                    showsIdentityFields: WishlistAddFlow.showsIdentityFields(
                        for: step,
                        isEditing: existing != nil
                    )
                )
            }
        }
        .watchScreenBackground()
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .onAppear(perform: populate)
    }

    private var showsBackToCatalog: Bool {
        existing == nil && (step == .custom || step == .catalogDetails)
    }

    private func detailsForm(showsIdentityFields: Bool) -> some View {
        VStack(spacing: 0) {
            HStack {
                if showsBackToCatalog {
                    Button {
                        Haptics.lightImpact()
                        step = WishlistAddFlow.stepAfterLeavingDetails()
                        errorMessage = nil
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                    }
                    .accessibilityLabel("Back")
                    .accessibilityIdentifier("wishlist-close")
                }
                Spacer()
                CloseIconButton(accessibilityID: showsBackToCatalog ? "wishlist-details-close" : "wishlist-close") {
                    dismiss()
                }
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.xs)

            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                    if let selectedSample, !showsIdentityFields {
                        HStack(spacing: AppTheme.Space.md) {
                            WatchArtworkView(sample: selectedSample, size: 72, presentation: .plain)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(WatchNameFormatting.displayTitle(brand: selectedSample.brand, model: selectedSample.model))
                                    .font(AppTheme.Typography.headline)
                                    .tracking(AppTheme.Tracking.headline)
                                    .foregroundStyle(AppTheme.Color.textPrimary)
                                Text(selectedSample.referenceNumber)
                                    .font(AppTheme.Typography.watchRowReference)
                                    .monospacedDigit()
                                    .tracking(AppTheme.Tracking.numeric)
                                    .foregroundStyle(AppTheme.Color.textSecondary)
                            }
                        }
                    }

                    if showsIdentityFields {
                        LabeledField(title: "Brand", text: $brand, accessibilityID: "wishlist-brand")
                        LabeledField(title: "Model", text: $model, accessibilityID: "wishlist-model")
                        LabeledField(title: "Reference", text: $reference, accessibilityID: "wishlist-reference")
                    }

                    LabeledField(title: "Target price", text: $targetPrice, keyboard: .decimalPad, accessibilityID: "wishlist-price")

                    VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                        Text("Notes")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                        TextEditor(text: $notes)
                            .font(AppTheme.Typography.body)
                            .frame(minHeight: 88)
                            .padding(AppTheme.Space.xs)
                            .background(AppTheme.Color.surfaceSecondary)
                            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous))
                            .accessibilityIdentifier("wishlist-notes")
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.negative)
                    }

                    PrimaryButton(
                        title: existing == nil ? "Add to Wishlist" : "Save changes",
                        accessibilityID: existing == nil ? "wishlist-save" : "wishlist-edit-save",
                        action: save
                    )
                }
                .padding(AppTheme.Space.md)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private func populate() {
        guard let existing else { return }
        step = .edit
        brand = existing.brand ?? ""
        model = existing.model ?? ""
        reference = existing.reference ?? ""
        if let cents = existing.estimatedPriceCents {
            targetPrice = String(cents / 100)
        }
        notes = existing.notes ?? ""
        artworkStyle = existing.artworkStyle
    }

    private func selectCatalogSample(_ sample: SampleWatchReference) {
        Haptics.selection()
        apply(sample)
        step = WishlistAddFlow.stepAfterSelectingCatalogSample()
    }

    private func apply(_ sample: SampleWatchReference) {
        selectedSample = sample
        catalogID = sample.id
        brand = sample.brand
        model = sample.model
        reference = sample.referenceNumber
        targetPrice = String(sample.estimatedMarketValueCents / 100)
        artworkStyle = sample.artworkStyle
        notes = ""
        errorMessage = nil
    }

    private func save() {
        errorMessage = nil
        do {
            if var existing {
                let trimmedBrand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
                let trimmedModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmedBrand.isEmpty, !trimmedModel.isEmpty else {
                    errorMessage = "Brand and model are required."
                    return
                }
                existing.brand = trimmedBrand
                existing.model = trimmedModel
                existing.reference = reference.trimmingCharacters(in: .whitespacesAndNewlines)
                existing.estimatedPriceCents = CurrencyMath.cents(fromDollarString: targetPrice)
                existing.notes = WishlistAddFlow.trimmedNotes(notes)
                existing.artworkStyle = artworkStyle
                try appState.updateWishlistItem(existing)
            } else if let selectedSample, step == .catalogDetails {
                let draft = WishlistAddFlow.draft(from: selectedSample, targetPrice: targetPrice, notes: notes)
                try appState.addWishlistItem(draft)
            } else if let draft = WishlistAddFlow.customDraft(
                brand: brand,
                model: model,
                reference: reference,
                targetPrice: targetPrice,
                notes: notes,
                artworkStyle: artworkStyle
            ) {
                try appState.addWishlistItem(draft)
            } else {
                errorMessage = "Brand and model are required."
                return
            }
            dismiss()
        } catch {
            errorMessage = "Could not save this wishlist item."
        }
    }
}
