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
    @State private var showDetails = false

    var body: some View {
        NavigationStack {
            Group {
                if existing != nil {
                    detailsForm(isCustom: true, showsIdentityFields: true)
                } else if step == .custom {
                    detailsForm(isCustom: true, showsIdentityFields: true)
                } else {
                    catalogPicker
                }
            }
            .watchScreenBackground()
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if step == .custom && existing == nil {
                        Button {
                            step = .catalog
                            errorMessage = nil
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .accessibilityLabel("Back")
                        .accessibilityIdentifier("wishlist-close")
                    } else {
                        CloseIconButton(accessibilityID: "wishlist-close") { dismiss() }
                    }
                }
            }
            .sheet(isPresented: $showDetails) {
                catalogDetailsSheet
            }
            .onAppear(perform: populate)
        }
    }

    private var navigationTitle: String {
        if existing != nil { return "Edit wishlist item" }
        if step == .custom { return "Add custom watch" }
        return "Add a watch"
    }

    private var catalogPicker: some View {
        VStack(alignment: .leading, spacing: 0) {
            TextField("Search catalog", text: $query)
                .font(AppTheme.Typography.body)
                .padding(.horizontal, AppTheme.Space.sm)
                .frame(minHeight: AppTheme.TapTarget.minimum)
                .background(AppTheme.Color.surfaceSecondary)
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous))
                .padding(.horizontal, AppTheme.Space.md)
                .padding(.top, AppTheme.Space.sm)
                .accessibilityIdentifier("wishlist-catalog-search")

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(filteredCatalog.enumerated()), id: \.element.id) { index, sample in
                        Button {
                            Haptics.selection()
                            apply(sample)
                            showDetails = true
                        } label: {
                            catalogRow(sample, showsDivider: index < filteredCatalog.count - 1)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("wishlist-catalog-\(sample.id)")
                        .accessibilityLabel(sample.displayName)
                    }

                    if filteredCatalog.isEmpty {
                        Text("No catalog watches match that search.")
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(AppTheme.Space.md)
                    }

                    TextLinkButton(title: "Add custom watch", accessibilityID: "wishlist-add-custom") {
                        step = .custom
                        selectedSample = nil
                        catalogID = nil
                        brand = ""
                        model = ""
                        reference = ""
                        targetPrice = ""
                        notes = ""
                        artworkStyle = .generic
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, AppTheme.Space.md)
                    .padding(.bottom, AppTheme.Space.lg)
                }
            }
        }
        .accessibilityIdentifier("wishlist-catalog-picker")
    }

    private var filteredCatalog: [SampleWatchReference] {
        WishlistAddFlow.filteredCatalog(query: query)
    }

    private func catalogRow(_ sample: SampleWatchReference, showsDivider: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: AppTheme.Space.md) {
                WatchArtworkView(sample: sample, size: 64, presentation: .plain)
                VStack(alignment: .leading, spacing: 3) {
                    Text(sample.brand)
                        .font(AppTheme.Typography.headline)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                    Text(WatchNameFormatting.displayModel(brand: sample.brand, model: sample.model))
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                    Text(sample.referenceNumber)
                        .font(AppTheme.Typography.mono(size: 12, weight: .medium))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                Spacer()
                MoneyText(cents: sample.estimatedMarketValueCents, font: AppTheme.Typography.moneyCaption)
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.sm)
            .frame(minHeight: AppTheme.TapTarget.minimum)

            if showsDivider {
                HairlineDivider()
                    .padding(.leading, 64 + AppTheme.Space.md + AppTheme.Space.md)
            }
        }
    }

    private var catalogDetailsSheet: some View {
        NavigationStack {
            detailsForm(isCustom: false, showsIdentityFields: false)
                .watchScreenBackground()
                .navigationTitle("Add to wishlist")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        CloseIconButton(accessibilityID: "wishlist-details-close") { showDetails = false }
                    }
                }
        }
        .presentationDetents([.medium, .large])
    }

    private func detailsForm(isCustom: Bool, showsIdentityFields: Bool) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                if let selectedSample, !showsIdentityFields {
                    HStack(spacing: AppTheme.Space.md) {
                        WatchArtworkView(sample: selectedSample, size: 72, presentation: .plain)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(selectedSample.brand)
                                .font(AppTheme.Typography.headline)
                                .tracking(AppTheme.Tracking.headline)
                                .foregroundStyle(AppTheme.Color.textPrimary)
                            Text(WatchNameFormatting.displayModel(brand: selectedSample.brand, model: selectedSample.model))
                                .font(AppTheme.Typography.callout)
                                .foregroundStyle(AppTheme.Color.textSecondary)
                            Text(selectedSample.referenceNumber)
                                .font(AppTheme.Typography.mono(size: 12, weight: .medium))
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
        step = .catalogDetails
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
            showDetails = false
            dismiss()
        } catch {
            errorMessage = "Could not save this wishlist item."
        }
    }
}
