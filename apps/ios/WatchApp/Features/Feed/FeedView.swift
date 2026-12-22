import SwiftUI

private enum FeedRoute: Hashable {
    case inbox
    case thread(UUID)
}

struct FeedView: View {
    @EnvironmentObject private var appState: AppState
    @State private var path: [FeedRoute] = []
    @State private var showCompose = false
    @State private var showBlockedUsers = false
    @State private var reportingPost: FeedPost?
    @State private var blockingPost: FeedPost?
    @State private var menuPost: FeedPost?
    @State private var selectedPost: FeedPost?

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                TabScreenHeader(
                    title: "Feed",
                    accessibilityID: "tab-header-feed",
                    actionTitle: appState.isFeedUnlocked ? "Post" : nil,
                    actionSystemImage: appState.isFeedUnlocked ? "square.and.pencil" : nil,
                    actionAccessibilityID: "feed-compose",
                    actionAccessibilityLabel: "Compose a wrist-shot post",
                    action: appState.isFeedUnlocked ? { showCompose = true } : nil,
                    trailingIconSystemImage: "bubble.left.and.bubble.right",
                    trailingIconAccessibilityID: "feed-messages",
                    trailingIconAccessibilityLabel: "Messages",
                    trailingIconShowsBadge: appState.unreadMessageCount > 0,
                    trailingIconAction: { path.append(.inbox) }
                )

                Group {
                    if appState.isFeedUnlocked {
                        unlockedFeed
                    } else {
                        FeedUnlockGateView()
                    }
                }
            }
            .watchTabTopSafeArea()
            .watchScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: FeedRoute.self) { route in
                switch route {
                case .inbox:
                    MessagesInboxView { threadID in
                        path.append(.thread(threadID))
                    }
                case .thread(let threadID):
                    MessageThreadView(threadID: threadID)
                }
            }
            .background {
                if showCompose || showBlockedUsers || reportingPost != nil {
                    Color.clear.watchHidesTabBar()
                }
            }
            .customPopup(
                isPresented: $showCompose,
                style: .fullCard,
                accessibilityID: "feed-compose-popup",
                closeAccessibilityID: "feed-compose-popup-close",
                showsCloseButton: false
            ) {
                ComposePostSheet()
            }
            .customPopup(
                isPresented: $showBlockedUsers,
                style: .fullCard,
                accessibilityID: "feed-blocked-popup",
                closeAccessibilityID: "feed-blocked-close",
                showsCloseButton: true
            ) {
                BlockedUsersView()
            }
            .customPopup(
                item: $reportingPost,
                style: .fullCard,
                accessibilityID: "feed-report-popup",
                closeAccessibilityID: "feed-report-popup-close",
                showsCloseButton: false
            ) { post in
                ReportPostSheet(post: post)
            }
            .confirmationDialog("Post options", isPresented: menuPresented, titleVisibility: .visible) {
                Button("Report Post") {
                    reportingPost = selectedPost
                }
                .accessibilityIdentifier("feed-report")
                if selectedPost?.authorID != appState.profile.id {
                    Button("Block User", role: .destructive) {
                        blockingPost = selectedPost
                    }
                    .accessibilityIdentifier("feed-block")
                }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Block this collector?", isPresented: blockAlertPresented) {
                Button("Block User", role: .destructive) {
                    if let blockingPost {
                        try? appState.blockUser(from: blockingPost)
                    }
                    blockingPost = nil
                }
                .accessibilityIdentifier("feed-block-confirm")
                Button("Cancel", role: .cancel) {
                    blockingPost = nil
                }
            } message: {
                Text("Their posts leave your feed immediately. You can unblock them later from Profile.")
            }
        }
    }

    private var unlockedFeed: some View {
        Group {
            if appState.feedPosts.isEmpty {
                if appState.blockedUsers.isEmpty {
                    EmptyState(
                        title: "No takes yet",
                        message: "Post a wrist shot, a rating, and a short note.",
                        actionTitle: "Compose a post",
                        actionSystemImage: "square.and.pencil",
                        actionAccessibilityID: "feed-empty-compose",
                        action: { showCompose = true }
                    )
                    .watchTabBarClearance()
                } else {
                    EmptyState(
                        title: "Your feed is quiet",
                        message: "Every visible take is from a collector you blocked. Manage blocked users to bring those posts back, or compose a new take.",
                        actionTitle: "Manage Blocked Users",
                        actionAccessibilityID: "feed-manage-blocked",
                        action: { showBlockedUsers = true },
                        secondaryTitle: "Compose a post",
                        secondaryAccessibilityID: "feed-empty-compose",
                        secondaryAction: { showCompose = true }
                    )
                    .accessibilityIdentifier("feed-empty-blocked")
                    .watchTabBarClearance()
                }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                        Text("Wrist shots from people you follow")
                            .font(AppTheme.Typography.title)
                            .tracking(AppTheme.Tracking.title)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                        ForEach(appState.feedPosts) { post in
                            FeedPostCard(
                                post: post,
                                onMenu: {
                                    selectedPost = post
                                    menuPost = post
                                },
                                onMessage: post.authorID == appState.profile.id ? nil : {
                                    openThread(from: post)
                                }
                            )
                        }
                    }
                    .padding(.horizontal, AppTheme.Space.md)
                    .padding(.bottom, AppTheme.Space.md)
                }
                .scrollIndicators(.hidden)
                .watchTabBarClearance()
            }
        }
    }

    private func openThread(from post: FeedPost) {
        let thread = appState.openOrCreateThread(
            for: MessageCollector(post: post),
            watchContext: nil
        )
        path.append(.thread(thread.id))
    }

    private var blockAlertPresented: Binding<Bool> {
        Binding(
            get: { blockingPost != nil },
            set: { if !$0 { blockingPost = nil } }
        )
    }

    private var menuPresented: Binding<Bool> {
        Binding(
            get: { menuPost != nil },
            set: { if !$0 { menuPost = nil } }
        )
    }
}
