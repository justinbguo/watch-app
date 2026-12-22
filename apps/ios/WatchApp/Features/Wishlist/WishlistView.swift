import SwiftUI

struct WishlistView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showAdd = false
    @State private var isReordering = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                TabScreenHeader(
                    title: "Wishlist",
                    accessibilityID: "tab-header-wishlist",
                    actionTitle: appState.wishlist.isEmpty ? nil : "Add",
                    actionSystemImage: appState.wishlist.isEmpty ? nil : "plus",
                    actionAccessibilityID: appState.wishlist.isEmpty ? nil : "wishlist-add",
                    actionAccessibilityLabel: appState.wishlist.isEmpty ? nil : "Add a wishlist item",
                    action: appState.wishlist.isEmpty ? nil : { showAdd = true },
                    leadingTitle: appState.wishlist.count > 1 ? (isReordering ? "Done" : "Reorder") : nil,
                    leadingSystemImage: appState.wishlist.count > 1 ? (isReordering ? "checkmark" : "arrow.up.arrow.down") : nil,
                    leadingAccessibilityID: "wishlist-reorder",
                    leadingAction: appState.wishlist.count > 1 ? { isReordering.toggle() } : nil
                )

                Group {
                    if appState.wishlist.isEmpty {
                        EmptyState(
                            title: "Collect the watches you want",
                            message: "Rank targets, set a price, and move a watch into your collection when you buy it.",
                            actionTitle: "Add a wishlist item",
                            actionSystemImage: "plus",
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
            }
            .watchTabTopSafeArea()
            .watchScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: WishlistItem.self) { item in
                WishlistDetailView(item: item)
            }
            .background {
                if showAdd {
                    Color.clear.watchHidesTabBar()
                }
            }
            .customPopup(
                isPresented: $showAdd,
                style: .fullCard,
                accessibilityID: "wishlist-add-popup",
                closeAccessibilityID: "wishlist-add-popup-close",
                showsCloseButton: false
            ) {
                AddWishlistSheet()
            }
        }
    }

    private var rankedList: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(Array(appState.wishlist.enumerated()), id: \.element.id) { index, item in
                    NavigationLink(value: item) {
                        WatchListRow(
                            wishlistItem: item,
                            rank: index + 1,
                            showsDivider: index < appState.wishlist.count - 1
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.bottom, AppTheme.Space.md)
        }
        .scrollIndicators(.hidden)
        .watchTabBarClearance()
    }

    private var reorderList: some View {
        List {
            ForEach(appState.wishlist) { item in
                HStack(spacing: AppTheme.Space.sm) {
                    Text("\(item.rank + 1)")
                        .font(AppTheme.Typography.mono(size: 17, weight: .medium))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .frame(width: 24)
                    WatchArtworkView(item: item, size: AppTheme.Layout.watchRowArtwork, presentation: .plain)
                    Text(WatchNameFormatting.displayTitle(brand: item.brand, model: item.model))
                        .font(AppTheme.Typography.headline)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .listRowBackground(AppTheme.Color.canvas)
            }
            .onMove(perform: move)
        }
        .listStyle(.plain)
        .scrollIndicators(.hidden)
        .scrollContentBackground(.hidden)
        .scrollIndicators(.hidden)
        .environment(\.editMode, .constant(.active))
        .accessibilityIdentifier("wishlist-reorder-list")
        .watchTabBarClearance()
    }

    private func move(from source: IndexSet, to destination: Int) {
        var ids = appState.wishlist.map(\.id)
        ids.move(fromOffsets: source, toOffset: destination)
        try? appState.reorderWishlist(ids: ids)
    }
}

struct WishlistDetailView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    let item: WishlistItem

    @State private var showEdit = false
    @State private var showMove = false
    @State private var showDeleteConfirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                hero
                if let notes = current.notes, !notes.isEmpty {
                    VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                        Text("Notes")
                            .font(AppTheme.Typography.headline)
                            .tracking(AppTheme.Tracking.title)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                        Text(notes)
                            .font(AppTheme.Typography.body)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                PrimaryButton(
                    title: "Move to Collection",
                    accessibilityID: "move-to-collection-\(current.brand ?? "watch")"
                ) {
                    showMove = true
                }

                SecondaryButton(
                    title: "Edit",
                    systemImage: "pencil",
                    accessibilityID: "wishlist-edit-\(current.brand ?? "watch")"
                ) {
                    showEdit = true
                }

                SecondaryButton(
                    title: "Delete",
                    systemImage: "trash",
                    accessibilityID: "wishlist-delete-\(current.brand ?? "watch")",
                    isDestructive: true
                ) {
                    showDeleteConfirm = true
                }
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.md)
            .padding(.bottom, AppTheme.Space.xl)
        }
        .scrollIndicators(.hidden)
        .watchScreenBackground()
        .watchHidesTabBar()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .background {
            if showEdit || showMove {
                Color.clear.watchHidesTabBar()
            }
        }
        .customPopup(
            isPresented: $showEdit,
            style: .fullCard,
            accessibilityID: "wishlist-edit-popup",
            closeAccessibilityID: "wishlist-edit-popup-close",
            showsCloseButton: false
        ) {
            AddWishlistSheet(existing: current)
        }
        .customPopup(
            isPresented: $showMove,
            style: .fullCard,
            accessibilityID: "wishlist-move-popup",
            closeAccessibilityID: "wishlist-move-popup-close",
            showsCloseButton: false
        ) {
            MoveToCollectionSheet(item: current) {
                showMove = false
                dismiss()
            }
        }
        .alert("Remove from wishlist?", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) {
                try? appState.deleteWishlistItem(id: current.id)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the target from your ranked wishlist.")
        }
        .onChange(of: appState.wishlist.map(\.id)) { _, ids in
            if !ids.contains(item.id) {
                dismiss()
            }
        }
    }

    private var current: WishlistItem {
        appState.wishlist.first(where: { $0.id == item.id }) ?? item
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            WatchArtworkView(item: current, size: AppTheme.Layout.watchDetailHero, presentation: .hero)
                .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                Text(WatchNameFormatting.displayTitle(brand: current.brand, model: current.model))
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityIdentifier("wishlist-detail-name")
                if let reference = current.reference, !reference.isEmpty {
                    Text(reference)
                        .font(AppTheme.Typography.mono(size: 16, weight: .medium))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                if let price = current.estimatedPriceCents {
                    HStack(spacing: AppTheme.Space.xs) {
                        Text("Target")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                        MoneyText(cents: price, font: AppTheme.Typography.money)
                    }
                }
            }
        }
    }
}
