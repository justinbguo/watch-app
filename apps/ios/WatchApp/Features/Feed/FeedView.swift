import SwiftUI

private enum FeedRoute: Hashable {
    case inbox
    case thread(UUID)
}

struct FeedView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isTabActive) private var isTabActive
    @State private var path: [FeedRoute] = []
    @State private var showCompose = false
    @State private var showBlockedUsers = false
    @State private var reportingPost: FeedPost?
    @State private var blockingPost: FeedPost?
    @State private var menuPost: FeedPost?
    @State private var selectedPost: FeedPost?
    @State private var showInviteOverlay = false
    @State private var inviteOverlayDismissedUntilPreviewLeaves = false
    @State private var scrolledPastPreview = false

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

                feedContent
            }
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
                if isTabActive && (showCompose || showBlockedUsers || reportingPost != nil || showInviteOverlay) {
                    Color.clear.watchHidesTabBar()
                }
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
            .onChange(of: appState.isFeedUnlocked) { _, unlocked in
                if unlocked {
                    showInviteOverlay = false
                    inviteOverlayDismissedUntilPreviewLeaves = false
                    scrolledPastPreview = false
                }
            }
            .onChange(of: isTabActive) { _, active in
                if !active {
                    showInviteOverlay = false
                    scrolledPastPreview = false
                }
            }
        }
        .customPopup(
            isPresented: inviteOverlayPresented,
            style: .card,
            accessibilityID: "feed-invite-overlay",
            closeAccessibilityID: "feed-invite-close",
            showsCloseButton: true
        ) {
            FeedUnlockGateView()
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
            NavigationStack {
                BlockedUsersView()
            }
        }
        .customPopup(
            item: $reportingPost,
            style: .card,
            accessibilityID: "feed-report-popup",
            closeAccessibilityID: "feed-report-popup-close",
            showsCloseButton: false
        ) { post in
            ReportPostSheet(post: post)
        }
    }

    private var inviteOverlayPresented: Binding<Bool> {
        Binding(
            get: { isTabActive && showInviteOverlay && !appState.isFeedUnlocked },
            set: { presented in
                if presented {
                    presentInviteOverlayIfNeeded()
                } else if showInviteOverlay {
                    dismissInviteOverlay()
                }
            }
        )
    }

    @ViewBuilder
    private var feedContent: some View {
        if appState.feedPosts.isEmpty {
            emptyFeed
        } else {
            feedScroll
        }
    }

    @ViewBuilder
    private var emptyFeed: some View {
        if appState.isFeedUnlocked {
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
                .background(alignment: .topLeading) {
                    AccessibilityStageMarker(identifier: "feed-empty-blocked")
                }
                .watchTabBarClearance()
            }
        } else {
            EmptyState(
                title: "Invite 3 friends to unlock the feed",
                message: "Wrist shots from collectors you trust appear here after three friends join.",
                actionTitle: "Invite friends",
                actionAccessibilityID: "feed-locked-empty-invite",
                action: { presentInviteOverlayIfNeeded(force: true) }
            )
            .watchTabBarClearance()
        }
    }

    private var previewPosts: [FeedPost] {
        FeedPreviewGate.previewPosts(appState.feedPosts, unlocked: appState.isFeedUnlocked)
    }

    private var teaserPosts: [FeedPost] {
        FeedPreviewGate.teaserPosts(appState.feedPosts, unlocked: appState.isFeedUnlocked)
    }

    private var feedScroll: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: AppTheme.Space.md) {
                    Text("Wrist shots from people you follow")
                        .font(AppTheme.Typography.title)
                        .tracking(AppTheme.Tracking.title)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .id(Self.feedScrollTopID)
                    ForEach(previewPosts) { post in
                        postCard(post)
                    }
                    if !appState.isFeedUnlocked {
                        if isTabActive {
                            previewGateTrigger
                        }
                        teaserStack
                    }
                }
                .padding(.horizontal, AppTheme.Space.md)
                .padding(.bottom, AppTheme.Space.md)
            }
            .scrollIndicators(.hidden)
            .watchTabBarClearance()
            .background(alignment: .topLeading) {
                AccessibilityStageMarker(identifier: "feed-scroll")
            }
            .onChange(of: appState.isFeedUnlocked) { _, unlocked in
                guard unlocked else { return }
                proxy.scrollTo(Self.feedScrollTopID, anchor: .top)
            }
            .onChange(of: isTabActive) { _, active in
                guard active, appState.isFeedUnlocked else { return }
                proxy.scrollTo(Self.feedScrollTopID, anchor: .top)
            }
        }
    }

    private static let feedScrollTopID = "feed-scroll-top"

    private var previewGateTrigger: some View {
        Color.clear
            .frame(height: 1)
            .accessibilityIdentifier("feed-preview-gate-trigger")
            .onAppear {
                guard isTabActive else { return }
                scrolledPastPreview = true
                presentInviteOverlayIfNeeded()
            }
            .onDisappear {
                // Overlay presentation can hide the tab bar and relayout the
                // trigger. Keep the dismissed flag until the collector actually
                // leaves the preview while the overlay is closed.
                guard FeedPreviewGate.shouldRefreshPreviewTrigger(overlayVisible: showInviteOverlay) else {
                    return
                }
                scrolledPastPreview = false
                inviteOverlayDismissedUntilPreviewLeaves = false
            }
    }

    @ViewBuilder
    private var teaserStack: some View {
        if teaserPosts.isEmpty {
            Color.clear.frame(height: AppTheme.Space.xxl)
        } else {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                ForEach(teaserPosts) { post in
                    postCard(post)
                        .blur(radius: 10)
                        .opacity(0.42)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .overlay(alignment: .top) {
                LinearGradient(
                    colors: [
                        AppTheme.Color.canvas.opacity(0.08),
                        AppTheme.Color.canvas.opacity(0.72)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)
            }
            .background(alignment: .topLeading) {
                AccessibilityStageMarker(identifier: "feed-preview-teaser")
            }
        }
    }

    private func postCard(_ post: FeedPost) -> some View {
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

    private func presentInviteOverlayIfNeeded(force: Bool = false) {
        guard isTabActive, !appState.isFeedUnlocked else { return }
        if force {
            inviteOverlayDismissedUntilPreviewLeaves = false
        }
        guard FeedPreviewGate.shouldPresentOverlay(
            unlocked: appState.isFeedUnlocked,
            scrolledPastPreview: force || scrolledPastPreview,
            dismissedUntilPreviewLeaves: inviteOverlayDismissedUntilPreviewLeaves,
            tabActive: isTabActive
        ) else { return }
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion) ?? AppTheme.Motion.quick) {
            showInviteOverlay = true
        }
    }

    private func dismissInviteOverlay() {
        inviteOverlayDismissedUntilPreviewLeaves = true
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.quick, reduceMotion: reduceMotion) ?? AppTheme.Motion.quick) {
            showInviteOverlay = false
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
