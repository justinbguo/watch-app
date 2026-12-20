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
                    List(appState.wishlist) { item in
                        Card {
                            VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                                Text(item.displayName)
                                    .font(Tokens.Typography.headline)
                                if let price = item.estimatedPrice {
                                    Text(CurrencyFormat.usd(price))
                                        .foregroundStyle(Tokens.Color.textSecondary)
                                }
                                if let notes = item.notes {
                                    Text(notes)
                                        .font(Tokens.Typography.caption)
                                        .foregroundStyle(Tokens.Color.textSecondary)
                                }
                                HStack {
                                    Button("Add to wishlist") {}
                                    Spacer()
                                    Button("Skip") {}
                                }
                                .font(Tokens.Typography.callout)
                            }
                        }
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                    }
                    .listStyle(.plain)
                }
            }
            .background(Tokens.Color.background)
            .navigationTitle("Wishlist")
        }
    }
}
