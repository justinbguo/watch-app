import SwiftUI

struct FeedView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showCompose = false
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
                EmptyState(
                    title: "No takes yet",
                    message: "Post a wrist shot, a rating, and a short note.",
                    actionTitle: "Compose a post",
                    action: { showCompose = true }
                )
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: Tokens.Space.md) {
                        OverlineLabel(text: "Collector feed")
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
                    .padding(.bottom, Tokens.Space.xxxl)
                }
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
