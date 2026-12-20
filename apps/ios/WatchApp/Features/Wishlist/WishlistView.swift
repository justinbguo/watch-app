import SwiftUI

struct WishlistView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showAdd = false
    @State private var editingItem: WishlistItem?
    @State private var movingItem: WishlistItem?
    @State private var pendingDelete: WishlistItem?
    @State private var isReordering = false

    var body: some View {
        NavigationStack {
            Group {
                if appState.wishlist.isEmpty {
                    EmptyState(
                        title: "Collect the watches you want",
                        message: "Rank targets, set a price, and move a watch into your collection when you buy it.",
                        actionTitle: "Add a wishlist item",
                        actionAccessibilityID: "wishlist-empty-add",
                        action: { showAdd = true }
                    )
                } else if isReordering {
                    reorderList
                } else {
                    rankedList
                }
            }
            .watchScreenBackground()
            .navigationTitle("Wishlist")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add") { showAdd = true }
                        .accessibilityLabel("Add a wishlist item")
                        .accessibilityIdentifier("wishlist-add")
                }
                if appState.wishlist.count > 1 {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(isReordering ? "Done" : "Reorder") {
                            isReordering.toggle()
                        }
                        .accessibilityIdentifier("wishlist-reorder")
                    }
                }
            }
            .sheet(isPresented: $showAdd) {
                AddWishlistSheet()
            }
            .sheet(item: $editingItem) { item in
                AddWishlistSheet(existing: item)
            }
            .sheet(item: $movingItem) { item in
                MoveToCollectionSheet(item: item) {
                    movingItem = nil
                }
            }
            .alert("Remove from wishlist?", isPresented: deleteBinding) {
                Button("Delete", role: .destructive) {
                    if let pendingDelete {
                        try? appState.deleteWishlistItem(id: pendingDelete.id)
                    }
                    pendingDelete = nil
                }
                Button("Cancel", role: .cancel) {
                    pendingDelete = nil
                }
            } message: {
                Text("This removes the target from your ranked wishlist.")
            }
        }
    }

    private var deleteBinding: Binding<Bool> {
        Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        )
    }

    private var rankedList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Space.md) {
                ForEach(Array(appState.wishlist.enumerated()), id: \.element.id) { index, item in
                    wishlistCard(item, rank: index + 1)
                }
            }
            .padding(Tokens.Space.md)
            .padding(.bottom, Tokens.Space.md)
        }
        .watchTabBarClearance()
    }

    private var reorderList: some View {
        List {
            ForEach(appState.wishlist) { item in
                HStack(spacing: Tokens.Space.sm) {
                    Text("\(item.rank + 1)")
                        .font(Tokens.Typography.headline.monospacedDigit())
                        .foregroundStyle(Tokens.Color.textSecondary)
                        .frame(width: 24)
                    Text(item.displayName)
                        .font(Tokens.Typography.headline)
                }
                .listRowBackground(Tokens.Color.surface)
            }
            .onMove(perform: move)
        }
        .listStyle(.plain)
        .environment(\.editMode, .constant(.active))
        .accessibilityIdentifier("wishlist-reorder-list")
        .watchTabBarClearance()
    }

    private func wishlistCard(_ item: WishlistItem, rank: Int) -> some View {
        Card {
            VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                HStack(alignment: .top, spacing: Tokens.Space.sm) {
                    Text("\(rank)")
                        .font(Tokens.Typography.title3.monospacedDigit())
                        .foregroundStyle(Tokens.Color.textSecondary)
                        .frame(width: 22, alignment: .leading)
                    WatchArtworkView(style: item.artworkStyle, size: 56)
                    VStack(alignment: .leading, spacing: Tokens.Space.xxs) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(item.displayName)
                                .font(Tokens.Typography.headline)
                                .foregroundStyle(Tokens.Color.textPrimary)
                                .lineLimit(2)
                                .minimumScaleFactor(0.85)
                            Spacer(minLength: Tokens.Space.xs)
                            SampleDataBadge()
                        }
                        if let reference = item.reference, !reference.isEmpty {
                            Text(reference)
                                .font(Tokens.Typography.caption.monospaced())
                                .foregroundStyle(Tokens.Color.textSecondary)
                        }
                        if let price = item.estimatedPriceCents {
                            HStack(spacing: Tokens.Space.xs) {
                                Text("Target")
                                    .font(Tokens.Typography.caption)
                                    .foregroundStyle(Tokens.Color.textSecondary)
                                MoneyText(cents: price, font: Tokens.Typography.moneyCaption)
                            }
                        }
                    }
                }
                if let notes = item.notes, !notes.isEmpty {
                    Text(notes)
                        .font(Tokens.Typography.caption)
                        .foregroundStyle(Tokens.Color.textSecondary)
                }
                PrimaryButton(title: "Move to Collection", accessibilityID: "move-to-collection-\(item.brand ?? "watch")") {
                    movingItem = item
                }
                HStack(spacing: Tokens.Space.sm) {
                    SecondaryButton(title: "Edit", accessibilityID: "wishlist-edit-\(item.brand ?? "watch")") {
                        editingItem = item
                    }
                    SecondaryButton(title: "Delete", accessibilityID: "wishlist-delete-\(item.brand ?? "watch")") {
                        pendingDelete = item
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func move(from source: IndexSet, to destination: Int) {
        var ids = appState.wishlist.map(\.id)
        ids.move(fromOffsets: source, toOffset: destination)
        try? appState.reorderWishlist(ids: ids)
    }
}
