import SwiftUI

struct WatchProfileView: View {
    @EnvironmentObject private var appState: AppState
    let watch: Watch

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Space.md) {
                Card {
                    VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                        Text(watch.displayName)
                            .font(Tokens.Typography.title)
                        if let reference = watch.reference {
                            Text(reference)
                                .font(Tokens.Typography.mono)
                                .foregroundStyle(Tokens.Color.textSecondary)
                        }
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                        HStack {
                            Text("Value over time")
                                .font(Tokens.Typography.headline)
                            Spacer()
                            SampleDataBadge()
                        }
                        if let value = appState.latestValuation(for: watch.id) {
                            Text(CurrencyFormat.usd(value.estimatedValue))
                                .font(Tokens.Typography.largeTitle)
                            Text("Estimate only. Not a guaranteed sale price.")
                                .font(Tokens.Typography.caption)
                                .foregroundStyle(Tokens.Color.textSecondary)
                        }
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                        labeled("Cost", watch.cost.map(CurrencyFormat.usd) ?? "—")
                        labeled("Box", boolLabel(watch.hasBox))
                        labeled("Papers", boolLabel(watch.hasPapers))
                        labeled("Condition", watch.condition ?? "—")
                        if let notes = watch.personalNotes, !notes.isEmpty {
                            labeled("Notes", notes)
                        }
                    }
                }
            }
            .padding(Tokens.Space.md)
        }
        .background(Tokens.Color.background)
        .navigationTitle("Watch")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .foregroundStyle(Tokens.Color.textSecondary)
            Spacer()
            Text(value)
                .multilineTextAlignment(.trailing)
        }
        .font(Tokens.Typography.body)
    }

    private func boolLabel(_ value: Bool?) -> String {
        switch value {
        case true: return "Yes"
        case false: return "No"
        case nil: return "—"
        }
    }
}
