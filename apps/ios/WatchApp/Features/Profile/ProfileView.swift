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
                            Text(appState.entitlementState.plan.displayName)
                                .font(Tokens.Typography.caption)
                                .padding(.horizontal, Tokens.Space.xs)
                                .padding(.vertical, Tokens.Space.xxs)
                                .overlay(
                                    Capsule()
                                        .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
                                )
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
                            MoneyText(cents: appState.collectionValueCents, font: Tokens.Typography.moneyLarge)
                            MoneyText(cents: appState.profitAndLossCents, font: Tokens.Typography.moneyCaption, signed: true)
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
                                    HStack {
                                        Text(watch.displayName)
                                        Spacer()
                                        if let value = appState.latestValuation(for: watch.id) {
                                            MoneyText(cents: value.estimatedValueCents, font: Tokens.Typography.caption)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Card {
                        VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                            Text("Membership")
                                .font(Tokens.Typography.headline)
                            Text(membershipCopy)
                                .font(Tokens.Typography.callout)
                                .foregroundStyle(Tokens.Color.textSecondary)
                            SecondaryButton(title: "Upgrade") {
                                appState.presentPaywall(.settingsUpgrade)
                            }
                            TextLinkButton(title: "Restore Purchases") {
                                appState.restorePurchases()
                            }
                        }
                    }
                }
                .padding(Tokens.Space.md)
            }
            .watchScreenBackground()
            .navigationTitle("Profile")
        }
    }

    private var membershipCopy: String {
        let limit = appState.entitlementState.watchLimit.map { "Up to \($0) watches" } ?? "Unlimited watches"
        if appState.entitlementState.status == .trialing {
            return "Trial active · \(limit)"
        }
        return "\(appState.entitlementState.plan.displayName) · \(limit)"
    }
}
