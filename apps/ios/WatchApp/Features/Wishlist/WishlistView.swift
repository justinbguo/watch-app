import SwiftUI

struct WishlistView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        NavigationStack {
            Group {
                if appState.wishlist.isEmpty {
                    EmptyState(
                        title: "Find your next watch",
                        message: "Recommendations use the makers, price range, and size from onboarding.",
                        actionTitle: "Show a recommendation",
                        action: { appState.addWishlistSample() }
                    )
                } else {
                    ScrollView {
                        VStack(spacing: Tokens.Space.md) {
                            ForEach(appState.wishlist) { item in
                                Card {
                                    VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                                        Text(item.displayName)
                                            .font(Tokens.Typography.headline)
                                        if let price = item.estimatedPriceCents {
                                            MoneyText(cents: price, font: Tokens.Typography.moneyCaption)
                                        }
                                        if let notes = item.notes {
                                            Text(notes)
                                                .font(Tokens.Typography.caption)
                                                .foregroundStyle(Tokens.Color.textSecondary)
                                        }
                                        SampleDataBadge()
                                    }
                                }
                            }
                        }
                        .padding(Tokens.Space.md)
                    }
                }
            }
            .watchScreenBackground()
            .navigationTitle("Wishlist")
        }
    }
}
