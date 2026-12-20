import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            CollectionView()
                .tabItem {
                    Label("Collection", systemImage: "watch.analog")
                }

            WishlistView()
                .tabItem {
                    Label("Wishlist", systemImage: "heart")
                }

            FeedView()
                .tabItem {
                    Label("Feed", systemImage: "rectangle.stack")
                }

            ProfileView()
                .tabItem {
                    Label("Profile", systemImage: "person.crop.circle")
                }
        }
        .tint(Tokens.Color.textPrimary)
    }
}
