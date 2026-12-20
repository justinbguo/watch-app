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
                    actionTitle: "Add",
                    actionSystemImage: "plus",
                    actionAccessibilityID: "wishlist-add",
                    actionAccessibilityLabel: "Add a wishlist item",
                    action: { showAdd = true },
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
            .watchScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: WishlistItem.self) { item in
                WishlistDetailView(item: item)
            }
            .sheet(isPresented: $showAdd) {
                AddWishlistSheet()
            }
        }
    }

    private var rankedList: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(Array(appState.wishlist.enumerated()), id: \.element.id) { index, item in
                    NavigationLink(value: item) {
                        wishlistRow(item, rank: index + 1, showsDivider: index < appState.wishlist.count - 1)
                    }
                    .buttonStyle(.plain)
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
                        .font(AppTheme.Typography.mono(size: 17, weight: .medium))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .frame(width: 24)
                    WatchArtworkView(item: item, size: 44, presentation: .plain)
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
        .scrollContentBackground(.hidden)
        .environment(\.editMode, .constant(.active))
        .accessibilityIdentifier("wishlist-reorder-list")
        .watchTabBarClearance()
    }

    private func wishlistRow(_ item: WishlistItem, rank: Int, showsDivider: Bool) -> some View {
        let title = WatchNameFormatting.displayTitle(brand: item.brand, model: item.model)

        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: AppTheme.Space.md) {
                Text("\(rank)")
                    .font(AppTheme.Typography.mono(size: 20, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textTertiary)
                    .frame(width: 22, alignment: .leading)
                WatchArtworkView(item: item, size: 88, presentation: .plain)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(AppTheme.Typography.headline)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if let reference = item.reference, !reference.isEmpty {
                        Text(reference)
                            .font(AppTheme.Typography.mono(size: 12, weight: .medium))
                            .monospacedDigit()
                            .tracking(AppTheme.Tracking.numeric)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .lineLimit(1)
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
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textTertiary)
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.md)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(item.displayName)
            .accessibilityIdentifier("wishlist-row-\(item.brand ?? "watch")")

            if showsDivider {
                HairlineDivider()
                    .padding(.leading, 22 + AppTheme.Space.md + 88 + AppTheme.Space.md)
            }
        }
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
                    accessibilityID: "wishlist-delete-\(current.brand ?? "watch")"
                ) {
                    showDeleteConfirm = true
                }
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.md)
            .padding(.bottom, AppTheme.Space.xl)
        }
        .watchScreenBackground()
        .watchHidesTabBar()
        .navigationTitle("Wishlist")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .sheet(isPresented: $showEdit) {
            AddWishlistSheet(existing: current)
        }
        .sheet(isPresented: $showMove) {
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
            WatchArtworkView(item: current, size: 220, presentation: .hero)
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
