import SwiftUI

/// The watch a post is about, from either list.
enum ComposeSubject: Hashable {
    case owned(Watch)
    case wishlist(WishlistItem)
    /// The watch on an edited post that has since left both lists.
    case past(FeedPost)

    var id: UUID {
        switch self {
        case .owned(let watch): watch.id
        case .wishlist(let item): item.id
        case .past(let post): post.id
        }
    }

    var displayName: String {
        switch self {
        case .owned(let watch): watch.displayName
        case .wishlist(let item): item.displayName
        case .past(let post): post.resolvedWatchName
        }
    }

    var brand: String? {
        switch self {
        case .owned(let watch): watch.brand
        case .wishlist(let item): item.brand
        case .past: nil
        }
    }

    var model: String? {
        switch self {
        case .owned(let watch): watch.model
        case .wishlist(let item): item.model
        case .past: nil
        }
    }

    var reference: String? {
        switch self {
        case .owned(let watch): watch.reference
        case .wishlist(let item): item.reference
        case .past: nil
        }
    }

    var artworkStyle: WatchArtworkStyle {
        switch self {
        case .owned(let watch): watch.artworkStyle
        case .wishlist(let item): item.artworkStyle
        case .past(let post): post.artworkStyle ?? .generic
        }
    }

    var sourceLabel: String {
        switch self {
        case .owned: "From your collection"
        case .wishlist: "From your wishlist"
        case .past: "No longer in your lists"
        }
    }

    var bundledImageName: String? {
        WatchArtworkAsset.bundledImageName(
            slug: nil,
            brand: brand,
            model: model,
            reference: reference,
            style: artworkStyle
        )
    }
}

struct ComposeWatchPicker: View {
    enum Source: String, CaseIterable, Identifiable {
        case collection = "Collection"
        case wishlist = "Wishlist"

        var id: String { rawValue }
    }

    @EnvironmentObject private var appState: AppState
    let selection: ComposeSubject?
    /// `nil` when the collector taps the selected watch to clear it.
    var onPick: (ComposeSubject?) -> Void

    @State private var source: Source

    init(selection: ComposeSubject?, startsOnWishlist: Bool, onPick: @escaping (ComposeSubject?) -> Void) {
        self.selection = selection
        self.onPick = onPick
        _source = State(initialValue: startsOnWishlist ? .wishlist : .collection)
    }

    private let columns = [
        GridItem(.flexible(), spacing: AppTheme.Space.sm),
        GridItem(.flexible(), spacing: AppTheme.Space.sm)
    ]

    private var subjects: [ComposeSubject] {
        switch source {
        case .collection: appState.watches.map(ComposeSubject.owned)
        case .wishlist: appState.wishlist.map(ComposeSubject.wishlist)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            EditorialRailRow(
                options: Source.allCases,
                selection: $source,
                title: \.rawValue,
                accessibilityID: { "feed-compose-source-\($0.rawValue.lowercased())" }
            )
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.xs)

            ScrollView {
                if subjects.isEmpty {
                    Text(source == .collection
                        ? "No watches in your collection yet. Add one from the Collection tab."
                        : "Nothing saved yet. Tap a heart in the Wishlist tab.")
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(AppTheme.Space.md)
                        .accessibilityIdentifier("feed-compose-watches-empty")
                } else {
                    LazyVGrid(columns: columns, spacing: AppTheme.Space.md) {
                        ForEach(subjects, id: \.id) { subject in
                            card(subject)
                        }
                    }
                    .padding(.horizontal, AppTheme.Space.md)
                    .padding(.top, AppTheme.Space.sm)
                    .padding(.bottom, AppTheme.Space.lg)
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func card(_ subject: ComposeSubject) -> some View {
        let isSelected = selection?.id == subject.id
        return SelectableWatchCard(
            title: WatchNameFormatting.displayModel(brand: subject.brand, model: subject.model),
            subtitle: subject.brand ?? "",
            isSelected: isSelected,
            accessibilityLabel: subject.displayName,
            accessibilityID: "feed-compose-watch-\(subject.displayName)",
            action: { onPick(isSelected ? nil : subject) }
        ) {
            switch subject {
            case .owned(let watch):
                WatchArtworkView(
                    watch: watch,
                    size: AppTheme.Layout.collectionTwoColumnArtwork,
                    presentation: .studio
                )
            case .wishlist, .past:
                WatchArtworkView(
                    style: subject.artworkStyle,
                    reference: subject.reference,
                    brand: subject.brand,
                    model: subject.model,
                    size: AppTheme.Layout.collectionTwoColumnArtwork,
                    presentation: .studio
                )
            }
        }
    }
}
