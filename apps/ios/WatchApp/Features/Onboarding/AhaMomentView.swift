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
            VStack(alignment: .leading, spacing: Tokens.Space.lg) {
                OverlineLabel(text: "Identified")
                Text("Your first watch")
                    .font(Tokens.Typography.display)
                    .foregroundStyle(Tokens.Color.textPrimary)
                    .accessibilityIdentifier("aha-title")

                Card {
                    VStack(alignment: .leading, spacing: Tokens.Space.md) {
                        HStack(alignment: .top, spacing: Tokens.Space.md) {
                            WatchArtworkView(style: artwork, size: 76)
                            VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                                Text(displayName)
                                    .font(Tokens.Typography.title3)
                                    .foregroundStyle(Tokens.Color.textPrimary)
                                if let identification, identification.confidence > 0 {
                                    ConfidenceBadge(confidence: identification.confidence)
                                }
                                SampleDataBadge()
                            }
                        }

                        HairlineDivider()

                        HStack {
                            VStack(alignment: .leading, spacing: Tokens.Space.xxs) {
                                Text("Estimated value")
                                    .font(Tokens.Typography.caption)
                                    .foregroundStyle(Tokens.Color.textSecondary)
                                MoneyText(cents: collectionTotalCents, font: Tokens.Typography.money)
                            }
                            Spacer()
                            SparklineView(values: identification?.historicalSeries.map(\.valueCents) ?? [collectionTotalCents])
                                .frame(width: 112, height: 44)
                        }

                        Text("Estimate only. Sample values until a licensed source is chosen.")
                            .font(Tokens.Typography.caption)
                            .foregroundStyle(Tokens.Color.textSecondary)
                    }
                }
                .accessibilityIdentifier("aha-result")

                Card {
                    VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                        Text("Confirm or edit")
                            .font(Tokens.Typography.headline)
                        LabeledField(title: "Brand", text: $brand, accessibilityID: "field-brand")
                        LabeledField(title: "Model", text: $model, accessibilityID: "field-model")
                        LabeledField(title: "Reference", text: $reference, accessibilityID: "field-reference")
                        LabeledField(title: "Purchase price", text: $purchasePrice, keyboard: .decimalPad, accessibilityID: "field-cost")
                        LabeledField(title: "Estimated value", text: $estimatedValue, keyboard: .decimalPad, accessibilityID: "field-value")
                    }
                }

                Card {
                    HStack {
                        Text("Collection total")
                            .font(Tokens.Typography.headline)
                        Spacer()
                        MoneyText(cents: collectionTotalCents, font: Tokens.Typography.moneyCaption)
                    }
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(Tokens.Typography.caption)
                        .foregroundStyle(Tokens.Color.negative)
                }

                PrimaryButton(title: "Save to collection", accessibilityID: "aha-save", action: onConfirm)
            }
            .padding(Tokens.Space.lg)
        }
    }

    private var displayName: String {
        let name = [brand, model].filter { !$0.isEmpty }.joined(separator: " ")
        return name.isEmpty ? "Confirm the watch" : name
    }
}
