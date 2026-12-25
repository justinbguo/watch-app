import SwiftUI

enum SocialRoute: Hashable {
    case inbox
    case thread(UUID)
    case notifications
    case collector(UUID)
    case post(UUID, commentID: UUID? = nil, startsComment: Bool = false)
    case follows(UUID, FollowListKind)
    case watch(Watch)
    case collectorWatch(CollectorWatch, ownerID: UUID, list: ProfileSection)
    case wishlist(WishlistWatch)
    case settings
    case appearance
    case blockedUsers
}

/// The content behind an ellipsis button and what its menu may do.
struct SocialMenu: Identifiable {
    var target: ReportTarget
    var author: MessageCollector
    var isMine: Bool

    var id: UUID { target.id }

    var title: String {
        switch target.type {
        case .post: return "Post options"
        case .comment: return "Comment options"
        case .message: return "Message options"
        case .profile: return "Profile options"
        }
    }
}

/// Navigation and pop-ups shared by every tab that shows posts, comments, or
/// collectors. Each tab owns one instance.
@MainActor
final class SocialRouter: ObservableObject {
    @Published var path: [SocialRoute] = []
    @Published var menu: SocialMenu?
    @Published var reporting: ReportTarget?
    @Published var blocking: MessageCollector?
    @Published var profileSheet: ProfilePresentedSheet?
    @Published var showsInvite = false
    @Published var showsLogWear = false
    @Published var showsAddWatch = false
    @Published var editing: FeedPost?
    @Published var deleting: FeedPost?

    var hasPopup: Bool {
        reporting != nil || profileSheet != nil || showsInvite || editing != nil || showsLogWear || showsAddWatch
    }

    func open(_ route: SocialRoute) {
        guard path.last != route else { return }
        path.append(route)
    }

    func message(_ collector: MessageCollector, appState: AppState) {
        let thread = appState.openOrCreateThread(for: collector, watchContext: nil)
        open(.thread(thread.id))
    }

    /// Leaves every page that belongs to a collector who was just blocked.
    func leavePages(of collectorID: UUID, posts: [FeedPost]) {
        let theirPosts = Set(posts.filter { $0.authorID == collectorID }.map(\.id))
        leavePages { route in
            switch route {
            case .collector(let id), .follows(let id, _), .collectorWatch(_, let id, _): id == collectorID
            case .post(let id, _, _): theirPosts.contains(id)
            default: false
            }
        }
    }

    func leavePages(ofPost postID: UUID) {
        leavePages { route in
            if case .post(postID, _, _) = route { true } else { false }
        }
    }

    private func leavePages(where isGone: (SocialRoute) -> Bool) {
        if let firstRemoved = path.firstIndex(where: isGone) {
            path.removeSubrange(firstRemoved...)
        }
    }
}

extension View {
    /// Apply inside the `NavigationStack`.
    func socialDestinations() -> some View {
        navigationDestination(for: SocialRoute.self) { route in
            switch route {
            case .inbox:
                MessagesInboxView()
            case .thread(let threadID):
                MessageThreadView(threadID: threadID)
            case .notifications:
                NotificationsView()
            case .collector(let id):
                CollectorProfileView(collectorID: id)
            case .post(let id, let commentID, let startsComment):
                PostDetailView(postID: id, targetCommentID: commentID, startsComment: startsComment)
            case .follows(let id, let kind):
                FollowListView(collectorID: id, kind: kind)
            case .watch(let watch):
                WatchProfileView(watch: watch)
            case .collectorWatch(let watch, let ownerID, let list):
                CollectorWatchView(watch: watch, ownerID: ownerID, list: list)
            case .wishlist(let watch):
                SavedWishlistDestination(watch: watch)
            case .settings:
                SettingsView()
            case .appearance:
                AppearanceSettingsView()
            case .blockedUsers:
                BlockedUsersView()
            }
        }
    }

    /// Apply to the `NavigationStack` itself so pop-ups cover pushed pages.
    func socialPopups(_ router: SocialRouter) -> some View {
        modifier(SocialPopups(router: router))
    }
}

private struct SavedWishlistDestination: View {
    @EnvironmentObject private var appState: AppState
    let watch: WishlistWatch

    var body: some View {
        WishlistDetailView(watch: watch, saved: watch.savedItem(in: appState.wishlist))
    }
}

private struct SocialPopups: ViewModifier {
    @EnvironmentObject private var appState: AppState
    @Environment(\.isTabActive) private var isTabActive
    @ObservedObject var router: SocialRouter
    @State private var addWatchStage: AddWatchStage = AddWatchFlow.initialStage

    func body(content: Content) -> some View {
        content
            .confirmationDialog(
                router.menu?.title ?? "",
                isPresented: isPresent($router.menu),
                titleVisibility: .visible,
                presenting: router.menu
            ) { menu in
                if menu.isMine, menu.target.type == .comment {
                    Button("Delete Comment", role: .destructive) {
                        try? appState.deleteComment(commentID: menu.target.id)
                    }
                    .accessibilityIdentifier("comment-delete")
                } else if menu.isMine, let post = appState.feedPosts.first(where: { $0.id == menu.target.id }) {
                    Button("Edit Post") { router.editing = post }
                        .accessibilityIdentifier("post-edit")
                    Button("Delete Post", role: .destructive) { router.deleting = post }
                        .accessibilityIdentifier("post-delete")
                } else {
                    Button(menu.target.title) {
                        router.reporting = menu.target
                    }
                    .accessibilityIdentifier("feed-report")
                }
                if !menu.isMine {
                    Button("Block User", role: .destructive) {
                        router.blocking = menu.author
                    }
                    .accessibilityIdentifier("feed-block")
                }
                Button("Cancel", role: .cancel) {}
            }
            .alert(
                "Block this collector?",
                isPresented: isPresent($router.blocking),
                presenting: router.blocking
            ) { collector in
                Button("Block User", role: .destructive) {
                    let posts = appState.feedPosts
                    try? appState.blockUser(collector)
                    router.leavePages(of: collector.id, posts: posts)
                }
                .accessibilityIdentifier("feed-block-confirm")
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("Their posts and comments leave your feed immediately. You can unblock them later in Settings.")
            }
            .alert(
                "Delete this post?",
                isPresented: isPresent($router.deleting),
                presenting: router.deleting
            ) { post in
                Button("Delete Post", role: .destructive) {
                    router.leavePages(ofPost: post.id)
                    try? appState.deleteFeedPost(id: post.id)
                }
                .accessibilityIdentifier("post-delete-confirm")
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("This also removes its likes and comments. You cannot undo it.")
            }
            .customPopup(
                item: $router.editing,
                style: .fullScreen,
                accessibilityID: "feed-edit-popup",
                closeAccessibilityID: "feed-edit-popup-close",
                showsCloseButton: false,
                allowsBackdropDismiss: false,
                allowsDragDismiss: false
            ) { post in
                ComposePostSheet(editing: post)
            }
            .customPopup(
                isPresented: Binding(
                    get: { isTabActive && router.showsInvite },
                    set: { router.showsInvite = $0 }
                ),
                style: .tray,
                accessibilityID: "feed-invite-overlay",
                closeAccessibilityID: "feed-invite-close",
                showsCloseButton: false
            ) {
                FeedUnlockGateView()
            }
            .customPopup(
                isPresented: $router.showsAddWatch,
                style: AddWatchFlow.usesFullScreenChrome(for: addWatchStage) ? .fullScreen : .fullCard,
                accessibilityID: "add-watch-overlay",
                closeAccessibilityID: "add-watch-overlay-close",
                showsCloseButton: false,
                allowsBackdropDismiss: !AddWatchFlow.usesFullScreenChrome(for: addWatchStage),
                allowsDragDismiss: !AddWatchFlow.usesFullScreenChrome(for: addWatchStage)
            ) {
                AddWatchSheet(onStageChange: { addWatchStage = $0 })
            }
            .onChange(of: router.showsAddWatch) { _, isShown in
                if isShown { addWatchStage = AddWatchFlow.initialStage }
            }
            .customPopup(
                isPresented: $router.showsLogWear,
                style: .fullScreen,
                accessibilityID: "log-wear-popup",
                closeAccessibilityID: "log-wear-popup-close",
                showsCloseButton: false,
                allowsBackdropDismiss: false,
                allowsDragDismiss: false
            ) {
                LogWearSheet(
                    watches: PortfolioAggregator.sortedWatches(
                        appState.watches,
                        valuations: appState.valuations,
                        sort: .recentlyAdded,
                        query: ""
                    )
                )
            }
            .customPopup(
                item: $router.reporting,
                style: .card,
                accessibilityID: "feed-report-popup",
                closeAccessibilityID: "feed-report-popup-close",
                showsCloseButton: false
            ) { target in
                ReportContentSheet(target: target)
            }
            .customPopup(
                item: $router.profileSheet,
                style: .tray,
                accessibilityID: "profile-edit-popup",
                closeAccessibilityID: "profile-edit-popup-close",
                showsCloseButton: false
            ) { sheet in
                switch sheet {
                case .editProfile:
                    EditProfileSheet()
                }
            }
            .environmentObject(router)
    }

    private func isPresent<Item>(_ item: Binding<Item?>) -> Binding<Bool> {
        Binding(
            get: { item.wrappedValue != nil },
            set: { if !$0 { item.wrappedValue = nil } }
        )
    }
}
