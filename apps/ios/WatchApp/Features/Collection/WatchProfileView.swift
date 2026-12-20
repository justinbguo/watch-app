import SwiftUI

struct WatchProfileView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    let watch: Watch

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Space.md) {
                Card {
                    HStack(alignment: .top, spacing: Tokens.Space.md) {
                        WatchArtworkView(style: current.artworkStyle, size: 84)
                        VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                            Text(current.displayName)
                                .font(Tokens.Typography.title)
                            if let reference = current.reference {
                                Text(reference)
                                    .font(Tokens.Typography.mono)
                                    .foregroundStyle(Tokens.Color.textSecondary)
                            }
                            if let confidence = current.identificationConfidence, confidence > 0 {
                                ConfidenceBadge(confidence: confidence)
                            }
                        }
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                        HStack {
                            Text("Value over time")
                                .font(Tokens.Typography.headline)
                            Spacer()
                            SampleDataBadge()
                        }
                        if let value = appState.latestValuation(for: current.id) {
                            MoneyText(cents: value.estimatedValueCents, font: Tokens.Typography.moneyLarge)
                            SparklineView(values: appState.series(for: current.id).map(\.estimatedValueCents))
                                .frame(height: 64)
                            Text("Estimate only. Not a guaranteed sale price.")
                                .font(Tokens.Typography.caption)
                                .foregroundStyle(Tokens.Color.textSecondary)
                        }
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                        labeled("Cost", current.costCents.map { CurrencyMath.formatUSD(cents: $0) } ?? "—")
                        if let cost = current.costCents, let value = appState.latestValuation(for: current.id)?.estimatedValueCents {
                            labeled("P&L", CurrencyMath.formatSignedUSD(cents: CurrencyMath.gainLossCents(valueCents: value, costCents: cost)))
                        }
                        labeled("Box", boolLabel(current.hasBox))
                        labeled("Papers", boolLabel(current.hasPapers))
                        labeled("Condition", current.condition ?? "—")
                        if let notes = current.personalNotes, !notes.isEmpty {
                            labeled("Notes", notes)
                        }
                    }
                }

                SecondaryButton(title: "Remove from collection") {
                    try? appState.deleteWatch(id: current.id)
                    dismiss()
                }
            }
            .padding(Tokens.Space.md)
        }
        .watchScreenBackground()
        .navigationTitle("Watch")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var current: Watch {
        appState.watches.first(where: { $0.id == watch.id }) ?? watch
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .foregroundStyle(Tokens.Color.textSecondary)
            Spacer()
            Text(value)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
        .font(Tokens.Typography.body)
    }

    private func boolLabel(_ value: Bool?) -> String {
        // Use Optional patterns so this stays exhaustive on Xcode 16.4 and newer compilers.
        switch value {
        case .some(true): return "Yes"
        case .some(false): return "No"
        case .none: return "—"
        }
    }
}
