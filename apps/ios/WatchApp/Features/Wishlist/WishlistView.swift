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
                    .watchTabBarClearance()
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
            VStack(spacing: 0) {
                ForEach(Array(appState.wishlist.enumerated()), id: \.element.id) { index, item in
                    wishlistRow(item, rank: index + 1, showsDivider: index < appState.wishlist.count - 1)
                }
            }
            .padding(.bottom, AppTheme.Space.md)
        }
        .watchTabBarClearance()
    }

    private var reorderList: some View {
        List {
            ForEach(appState.wishlist) { item in
                HStack(spacing: AppTheme.Space.sm) {
                    Text("\(item.rank + 1)")
                        .font(AppTheme.Typography.headline.monospacedDigit())
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .frame(width: 24)
                    WatchArtworkView(item: item, size: 44, presentation: .plain)
                    Text(item.displayName)
                        .font(AppTheme.Typography.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                }
                .listRowBackground(AppTheme.Color.canvas)
            }
            .onMove(perform: move)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.editMode, .constant(.active))
        .accessibilityIdentifier("wishlist-reorder-list")
        .watchTabBarClearance()
    }

    private func wishlistRow(_ item: WishlistItem, rank: Int, showsDivider: Bool) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            HStack(alignment: .center, spacing: AppTheme.Space.md) {
                Text("\(rank)")
                    .font(AppTheme.Typography.title3.monospacedDigit())
                    .foregroundStyle(AppTheme.Color.textTertiary)
                    .frame(width: 22, alignment: .leading)
                WatchArtworkView(item: item, size: 88, presentation: .plain)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.displayName)
                        .font(AppTheme.Typography.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(2)
                    if let reference = item.reference, !reference.isEmpty {
                        Text(reference)
                            .font(AppTheme.Typography.caption.monospacedDigit())
                            .foregroundStyle(AppTheme.Color.textSecondary)
                    }
                    if let price = item.estimatedPriceCents {
                        HStack(spacing: AppTheme.Space.xs) {
                            Text("Target")
                                .font(AppTheme.Typography.caption)
                                .foregroundStyle(AppTheme.Color.textSecondary)
                            MoneyText(cents: price, font: AppTheme.Typography.moneyCaption)
                        }
                    }
                    if let notes = item.notes, !notes.isEmpty {
                        Text(notes)
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: AppTheme.Space.md) {
                Button {
                    Haptics.mediumImpact()
                    movingItem = item
                } label: {
                    Text("Move to Collection")
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.accent)
                        .frame(minHeight: AppTheme.TapTarget.minimum)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("move-to-collection-\(item.brand ?? "watch")")

                Spacer()

                Button("Edit") {
                    editingItem = item
                }
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .accessibilityIdentifier("wishlist-edit-\(item.brand ?? "watch")")

                Button("Delete") {
                    pendingDelete = item
                }
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.negative)
                .accessibilityIdentifier("wishlist-delete-\(item.brand ?? "watch")")
            }
            .padding(.leading, 22 + AppTheme.Space.md)

            if showsDivider {
                HairlineDivider()
            }
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.md)
        .accessibilityElement(children: .contain)
    }

    private func move(from source: IndexSet, to destination: Int) {
        var ids = appState.wishlist.map(\.id)
        ids.move(fromOffsets: source, toOffset: destination)
        try? appState.reorderWishlist(ids: ids)
    }
}
