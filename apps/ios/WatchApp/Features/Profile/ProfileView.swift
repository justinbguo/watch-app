import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Space.md) {
                    Card {
                        VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                            Text(appState.profile.displayName ?? "Collector")
                                .font(Tokens.Typography.title)
                            if let bio = appState.profile.bio {
                                Text(bio)
                                    .font(Tokens.Typography.body)
                                    .foregroundStyle(Tokens.Color.textSecondary)
                            }
                            Text(appState.entitlement.tier.rawValue.capitalized)
                                .font(Tokens.Typography.caption)
                                .padding(.horizontal, Tokens.Space.xs)
                                .padding(.vertical, Tokens.Space.xxs)
                                .background(Tokens.Color.accentMuted)
                                .clipShape(Capsule())
                        }
                    }

                    Card {
                        VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                            HStack {
                                Text("Collection value")
                                    .font(Tokens.Typography.headline)
                                Spacer()
                                SampleDataBadge()
                            }
                            Text(CurrencyFormat.usd(appState.collectionValue))
                                .font(Tokens.Typography.largeTitle)
                            Text("P&L \(CurrencyFormat.usd(appState.profitAndLoss))")
                                .foregroundStyle(Tokens.Color.textSecondary)
                            Text(
                                appState.profile.showCollectionValue
                                    ? "Visible on your public profile."
                                    : "Private by default. Only you can see value and P&L."
                            )
                            .font(Tokens.Typography.caption)
                            .foregroundStyle(Tokens.Color.textSecondary)
                        }
                    }

                    Card {
                        VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                            Text("Collection")
                                .font(Tokens.Typography.headline)
                            if appState.watches.isEmpty {
                                Text("Watches you add appear here.")
                                    .foregroundStyle(Tokens.Color.textSecondary)
                            } else {
                                ForEach(appState.watches) { watch in
                                    Text(watch.displayName)
                                }
                            }
                        }
                    }
                }
                .padding(Tokens.Space.md)
            }
            .background(Tokens.Color.background)
            .navigationTitle("Profile")
        }
    }
}
