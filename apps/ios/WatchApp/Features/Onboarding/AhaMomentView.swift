import SwiftUI

enum ConfirmWatchPresentation {
    /// Matched catalog or photo identifications stay read-only. Manual entry
    /// with no catalog match keeps Brand, Model, Reference, and value editable.
    static func allowsIdentityEditing(identification: WatchIdentificationResult?) -> Bool {
        guard let identification else { return true }
        if identification.confidence <= 0 { return true }
        let brand = identification.brand.trimmingCharacters(in: .whitespacesAndNewlines)
        let model = identification.model.trimmingCharacters(in: .whitespacesAndNewlines)
        return brand.isEmpty || model.isEmpty
    }

    static func watchValueCents(
        estimatedValue: String,
        identification: WatchIdentificationResult?
    ) -> Int {
        CurrencyMath.cents(fromDollarString: estimatedValue)
            ?? identification?.estimatedMarketValueCents
            ?? 0
    }
}

struct AhaMomentView: View {
    let identification: WatchIdentificationResult?
    let artwork: WatchArtworkStyle
    @Binding var brand: String
    @Binding var model: String
    @Binding var reference: String
    @Binding var purchasePrice: String
    @Binding var estimatedValue: String
    @Binding var notes: String
    let collectionTotalCents: Int
    var errorMessage: String?
    var onConfirm: () -> Void

    private var allowsIdentityEditing: Bool {
        ConfirmWatchPresentation.allowsIdentityEditing(identification: identification)
    }

    private var watchValueCents: Int {
        ConfirmWatchPresentation.watchValueCents(
            estimatedValue: estimatedValue,
            identification: identification
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                    HStack(alignment: .center, spacing: AppTheme.Space.md) {
                        WatchArtworkView(
                            style: artwork,
                            reference: reference,
                            slug: WatchArtworkAsset.slug(brand: brand, model: model, reference: reference),
                            brand: brand,
                            model: model,
                            watchName: displayName,
                            size: AppTheme.Layout.confirmWatchArtwork,
                            presentation: .plain
                        )
                        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                            Text(displayName)
                                .font(AppTheme.Typography.title3)
                                .tracking(AppTheme.Tracking.headline)
                                .foregroundStyle(AppTheme.Color.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("aha-title")
                            if !reference.isEmpty {
                                Text(reference)
                                    .font(AppTheme.Typography.mono(size: 13, weight: .medium))
                                    .monospacedDigit()
                                    .tracking(AppTheme.Tracking.numeric)
                                    .foregroundStyle(AppTheme.Color.textSecondary)
                            }
                            if let identification, identification.confidence > 0 {
                                ConfidenceBadge(confidence: identification.confidence)
                            }
                            SampleDataBadge()
                        }
                    }

                    HairlineDivider()

                    HStack {
                        VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                            Text("Estimated value")
                                .font(AppTheme.Typography.caption)
                                .foregroundStyle(AppTheme.Color.textSecondary)
                            MoneyText(cents: watchValueCents, font: AppTheme.Typography.money)
                                .accessibilityIdentifier("aha-watch-value")
                        }
                        Spacer()
                        SparklineView(values: sparklineValues)
                            .frame(width: 112, height: 44)
                    }

                    Text("This estimate is a starting point.")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                    Color.clear
                        .frame(width: 1, height: 1)
                        .accessibilityElement()
                        .accessibilityIdentifier("aha-result")
                }

                VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                    HStack {
                        Text(allowsIdentityEditing ? "Enter the watch" : "Confirm")
                            .font(AppTheme.Typography.headline)
                            .tracking(AppTheme.Tracking.headline)
                        Spacer()
                        Text("Collection")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                        MoneyText(cents: collectionTotalCents, font: AppTheme.Typography.moneyCaption)
                            .accessibilityIdentifier("aha-collection-total")
                    }

                    if allowsIdentityEditing {
                        LabeledField(title: "Brand", text: $brand, accessibilityID: "field-brand")
                        LabeledField(title: "Model", text: $model, accessibilityID: "field-model")
                        LabeledField(title: "Reference", text: $reference, accessibilityID: "field-reference")
                        LabeledField(title: "Estimated value", text: $estimatedValue, keyboard: .decimalPad, accessibilityID: "field-value")
                    } else {
                        WatchDisplayFact(title: "Brand", value: brand, accessibilityID: "field-brand")
                        WatchDisplayFact(title: "Model", value: model, accessibilityID: "field-model")
                        WatchDisplayFact(title: "Reference", value: reference, monospaced: true, accessibilityID: "field-reference")
                        WatchDisplayFact(
                            title: "Estimated value",
                            value: CurrencyMath.formatUSD(cents: watchValueCents),
                            monospaced: true,
                            accessibilityID: "field-value"
                        )
                    }

                    LabeledField(title: "Purchase price", text: $purchasePrice, keyboard: .decimalPad, accessibilityID: "field-cost")
                    WatchNotesEditor(text: $notes, accessibilityID: "field-notes", minHeight: 88)
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.negative)
                }

                PrimaryButton(title: "Save to collection", accessibilityID: "aha-save", action: onConfirm)
                    .padding(.top, AppTheme.Space.sm)
            }
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.top, AppTheme.Space.md)
            .padding(.bottom, AppTheme.Space.xl)
        }
        .scrollIndicators(.hidden)
        .safeAreaPadding(.top, AppTheme.Space.sm)
    }

    private var displayName: String {
        let name = [brand, model].filter { !$0.isEmpty }.joined(separator: " ")
        return name.isEmpty ? "Confirm the watch" : name
    }

    private var sparklineValues: [Int] {
        let series = identification?.historicalSeries.map(\.valueCents) ?? []
        return series.isEmpty ? [watchValueCents] : series
    }
}
