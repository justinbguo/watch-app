import SwiftUI

struct FeedView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showCompose = false
    @State private var showBlockedUsers = false
    @State private var reportingPost: FeedPost?
    @State private var blockingPost: FeedPost?
    @State private var menuPost: FeedPost?
    @State private var selectedPost: FeedPost?

    var body: some View {
        NavigationStack {
            Group {
                if appState.isFeedUnlocked {
                    unlockedFeed
                } else {
                    FeedUnlockGateView()
                }
            }
            .watchScreenBackground()
            .navigationTitle("Feed")
            .toolbar {
                if appState.isFeedUnlocked {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Post") { showCompose = true }
                            .accessibilityIdentifier("feed-compose")
                            .accessibilityLabel("Compose a wrist-shot post")
                    }
                }
            }
            .sheet(isPresented: $showCompose) {
                ComposePostSheet()
            }
            .sheet(isPresented: $showBlockedUsers) {
                NavigationStack {
                    BlockedUsersView()
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Close") { showBlockedUsers = false }
                                    .accessibilityIdentifier("feed-blocked-close")
                            }
                        }
                }
            }
            .sheet(item: $reportingPost) { post in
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
                    VStack(alignment: .leading, spacing: Tokens.Space.md) {
                        Text("Wrist shots from people you follow")
                            .font(Tokens.Typography.title)
                            .foregroundStyle(Tokens.Color.textPrimary)
                        ForEach(appState.feedPosts) { post in
                            FeedPostCard(
                                post: post,
                                onMenu: {
                                    selectedPost = post
                                    menuPost = post
                                }
                            )
                        }
                    }
                    .padding(Tokens.Space.md)
                    .padding(.bottom, Tokens.Space.md)
                }
                .watchTabBarClearance()
            }
        }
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
