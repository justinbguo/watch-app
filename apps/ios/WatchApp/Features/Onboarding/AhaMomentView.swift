import SwiftUI

struct AhaMomentView: View {
    let identification: WatchIdentificationResult?
    let artwork: WatchArtworkStyle
    @Binding var brand: String
    @Binding var model: String
    @Binding var reference: String
    @Binding var purchasePrice: String
    @Binding var estimatedValue: String
    let collectionTotalCents: Int
    var errorMessage: String?
    var onConfirm: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                Text("Your first watch")
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityIdentifier("aha-title")

                VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                    HStack(alignment: .top, spacing: AppTheme.Space.md) {
                        WatchArtworkView(
                            style: artwork,
                            reference: reference,
                            slug: WatchArtworkAsset.slug(brand: brand, model: model, reference: reference),
                            brand: brand,
                            model: model,
                            watchName: displayName,
                            size: 72,
                            presentation: .plain
                        )
                        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                            Text(displayName)
                                .font(AppTheme.Typography.title3)
                                .tracking(AppTheme.Tracking.headline)
                                .foregroundStyle(AppTheme.Color.textPrimary)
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
                            MoneyText(cents: collectionTotalCents, font: AppTheme.Typography.money)
                        }
                        Spacer()
                        SparklineView(values: identification?.historicalSeries.map(\.valueCents) ?? [collectionTotalCents])
                            .frame(width: 112, height: 44)
                    }

                    Text("This estimate is a starting point. You can edit it before you save.")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                .accessibilityIdentifier("aha-result")

                VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                    HStack {
                        Text("Confirm or edit")
                            .font(AppTheme.Typography.headline)
                            .tracking(AppTheme.Tracking.headline)
                        Spacer()
                        Text("Collection")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                        MoneyText(cents: collectionTotalCents, font: AppTheme.Typography.moneyCaption)
                    }
                    LabeledField(title: "Brand", text: $brand, accessibilityID: "field-brand")
                    LabeledField(title: "Model", text: $model, accessibilityID: "field-model")
                    LabeledField(title: "Reference", text: $reference, accessibilityID: "field-reference")
                    LabeledField(title: "Purchase price", text: $purchasePrice, keyboard: .decimalPad, accessibilityID: "field-cost")
                    LabeledField(title: "Estimated value", text: $estimatedValue, keyboard: .decimalPad, accessibilityID: "field-value")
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
        .safeAreaPadding(.top, AppTheme.Space.sm)
    }

    private var displayName: String {
        let name = [brand, model].filter { !$0.isEmpty }.joined(separator: " ")
        return name.isEmpty ? "Confirm the watch" : name
    }
}
