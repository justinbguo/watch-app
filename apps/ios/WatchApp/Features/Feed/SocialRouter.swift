import SwiftUI

enum SocialRoute: Hashable {
    case inbox
    case thread(UUID)
    case notifications
    case collector(UUID)
    case post(UUID, commentID: UUID? = nil, startsComment: Bool = false)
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

    var hasPopup: Bool {
        reporting != nil || profileSheet != nil || showsInvite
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
        let firstRemoved = path.firstIndex { route in
            switch route {
            case .collector(let id): return id == collectorID
            case .post(let id, _, _): return theirPosts.contains(id)
            case .inbox, .thread, .notifications: return false
            }
        }
        if let firstRemoved {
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
            }
        }
    }

    /// Apply to the `NavigationStack` itself so pop-ups cover pushed pages.
    func socialPopups(_ router: SocialRouter) -> some View {
        modifier(SocialPopups(router: router))
    }
}

private struct SocialPopups: ViewModifier {
    @EnvironmentObject private var appState: AppState
    @Environment(\.isTabActive) private var isTabActive
    @ObservedObject var router: SocialRouter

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
                Text("Their posts and comments leave your feed immediately. You can unblock them later from Profile.")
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
                style: .card,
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
