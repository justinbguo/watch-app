import SwiftUI

struct FeedView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isTabActive) private var isTabActive
    @Environment(\.tabSelection) private var tabSelection
    @StateObject private var router = SocialRouter()
    @State private var section: FeedSection = .forYou
    @State private var showCompose = false
    @State private var showBlockedUsers = false
    @State private var wall = FeedGateWall()

    var body: some View {
        NavigationStack(path: $router.path) {
            VStack(spacing: 0) {
                TabScreenHeader(
                    title: "Feed",
                    accessibilityID: "tab-header-feed",
                    actionTitle: appState.isFeedUnlocked ? "Post" : nil,
                    actionSystemImage: appState.isFeedUnlocked ? "square.and.pencil" : nil,
                    actionAccessibilityID: "feed-compose",
                    actionAccessibilityLabel: "Compose a post",
                    action: appState.isFeedUnlocked ? { showCompose = true } : nil,
                    trailingIcons: [
                        HeaderIcon(
                            id: "feed-notifications",
                            systemImage: "bell",
                            label: "Notifications",
                            showsBadge: appState.unreadNotificationCount > 0,
                            action: { router.open(.notifications) }
                        ),
                        HeaderIcon(
                            id: "feed-messages",
                            systemImage: "bubble.left.and.bubble.right",
                            label: "Messages",
                            showsBadge: appState.unreadMessageCount > 0,
                            action: { router.open(.inbox) }
                        )
                    ]
                )

                feedContent
            }
            .watchScreenBackground()
            .watchStatusBarMask()
            .toolbar(.hidden, for: .navigationBar)
            .socialDestinations()
            .background {
                if isTabActive && (showCompose || showBlockedUsers || router.hasPopup) {
                    Color.clear.watchHidesTabBar()
                }
            }
            .onChange(of: isTabActive) { _, active in
                if active { appState.feedOpened() } else { router.showsInvite = false }
            }
            .onChange(of: router.showsInvite) { _, presented in
                if !presented { wall.dismiss() }
            }
        }
        .socialPopups(router)
        .customPopup(
            isPresented: $showCompose,
            style: .fullScreen,
            accessibilityID: "feed-compose-popup",
            closeAccessibilityID: "feed-compose-popup-close",
            showsCloseButton: false,
            allowsBackdropDismiss: false,
            allowsDragDismiss: false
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
    }

    @ViewBuilder
    private var feedContent: some View {
        if appState.feedPosts.isEmpty {
            emptyFeed
        } else {
            EditorialRailRow(
                options: FeedSection.allCases,
                selection: $section,
                title: \.rawValue,
                accessibilityID: { $0 == .forYou ? "feed-tab-for-you" : "feed-tab-following" }
            )
            .padding(.horizontal, AppTheme.Space.screenHorizontal)
            .onChange(of: section) { _, section in
                appState.track("feed_section_changed", properties: ["section": section.rawValue])
            }
            // Your new post is only in For you.
            .onChange(of: appState.feedPosts.first?.id) { _, _ in
                if appState.feedPosts.first?.authorID == appState.profile.id { section = .forYou }
            }
            if previewPosts.isEmpty && teaserPosts.isEmpty {
                emptyFollowing
            } else {
                feedScroll
            }
        }
    }

    private var emptyFollowing: some View {
        let followsAnyone = !followedIDs.isEmpty
        return EmptyState(
            title: followsAnyone ? "No posts yet" : "Follow a collector",
            message: followsAnyone
                ? "New posts from collectors you follow show up here."
                : "Posts from collectors you follow show up here.",
            actionTitle: "Find collectors",
            actionAccessibilityID: "feed-find-collectors",
            action: { tabSelection?.select(.leaderboard) }
        )
        .watchTabBarClearance()
    }

    private var followedIDs: Set<UUID> {
        Set(appState.followList(.following, of: appState.profile.id).map(\.id))
    }

    @ViewBuilder
    private var emptyFeed: some View {
        if appState.isFeedUnlocked {
            if appState.blockedUsers.isEmpty {
                EmptyState(
                    title: "No takes yet",
                    message: "Post a photo or a watch, with a short note.",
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
                title: CollectorPassTray.title,
                message: CollectorPassTray.subtitle,
                actionTitle: "Invite friends",
                actionAccessibilityID: "feed-locked-empty-invite",
                action: { router.showsInvite = true }
            )
            .watchTabBarClearance()
        }
    }

    private var previewPosts: [FeedPost] {
        // The gate applies first, so Following never shows a post the locked Feed hides.
        section.posts(
            FeedPreviewGate.previewPosts(appState.feedPosts, unlocked: appState.isFeedUnlocked),
            followedIDs: followedIDs
        )
    }

    private var teaserPosts: [FeedPost] {
        section.posts(
            FeedPreviewGate.teaserPosts(appState.feedPosts, unlocked: appState.isFeedUnlocked),
            followedIDs: followedIDs
        )
    }

    private var feedScroll: some View {
        ScrollViewReader { proxy in
            GeometryReader { viewport in
                ScrollView {
                    Group {
                        if appState.isFeedUnlocked {
                            LazyVStack(alignment: .leading, spacing: AppTheme.Space.md) {
                                ForEach(previewPosts) { postCard($0) }
                            }
                        } else {
                            // A lazy stack estimates its height, which would move the wall.
                            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                                ForEach(previewPosts) { postCard($0) }
                                if section == .forYou || !teaserPosts.isEmpty {
                                    FeedGateTeaser(post: teaserPosts.first, progress: appState.inviteGate.progressLabel) {
                                        router.showsInvite = true
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, AppTheme.Space.screenHorizontal)
                    .padding(.top, AppTheme.Space.sm)
                    .padding(.bottom, AppTheme.Space.md)
                    .id(Self.feedScrollTopID)
                    .background {
                        GeometryReader { content in
                            let frame = content.frame(in: .named(Self.scrollSpace))
                            Color.clear.onChange(of: frame) { _, frame in
                                checkWall(offset: -frame.minY, distanceToEnd: frame.maxY - viewport.size.height)
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .coordinateSpace(name: Self.scrollSpace)
            }
            .watchTabBarClearance()
            .background(alignment: .topLeading) {
                AccessibilityStageMarker(identifier: "feed-scroll")
            }
            .onChange(of: isTabActive) { _, active in
                guard active, router.path.isEmpty else { return }
                proxy.scrollTo(Self.feedScrollTopID, anchor: .top)
                wall.reset()
            }
            .onChange(of: section) { _, _ in
                proxy.scrollTo(Self.feedScrollTopID, anchor: .top)
                wall.reset()
            }
        }
    }

    private static let feedScrollTopID = "feed-scroll-top"
    private static let scrollSpace = "feed-scroll-space"

    private func checkWall(offset: CGFloat, distanceToEnd: CGFloat) {
        // Following can be shorter than the screen, which would open the tray at once.
        guard section == .forYou, isTabActive, !appState.isFeedUnlocked, router.path.isEmpty, !router.showsInvite else { return }
        var next = wall
        let shouldPresent = next.shouldPresent(offset: offset, distanceToEnd: distanceToEnd)
        if next != wall { wall = next }
        if shouldPresent {
            withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion)) {
                router.showsInvite = true
            }
        }
    }

    private func postCard(_ post: FeedPost) -> some View {
        FeedPostCard(
            post: post,
            onOpen: { router.open(.post(post.id)) },
            onComment: { router.open(.post(post.id, startsComment: true)) }
        )
    }
}

/// The fixed end of a locked Feed: one blurred post that cannot be scrolled past.
private struct FeedGateTeaser: View {
    let post: FeedPost?
    let progress: String
    var onInvite: () -> Void

    var body: some View {
        Color.clear
            .frame(height: AppTheme.Layout.feedGateTeaserHeight)
            .overlay(alignment: .top) {
                if let post {
                    FeedPostCard(post: post)
                        .blur(radius: 10)
                        .opacity(0.42)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .clipped()
            .overlay {
                LinearGradient(
                    colors: [AppTheme.Color.canvas.opacity(0.08), AppTheme.Color.canvas],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)
            }
            .overlay(alignment: .bottom) {
                VStack(spacing: AppTheme.Space.xs) {
                    Text("Invite friends to keep reading")
                        .font(AppTheme.Typography.headline)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                    Text(progress)
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                    SecondaryButton(title: "Invite friends", accessibilityID: "feed-gate-invite", action: onInvite)
                        .padding(.top, AppTheme.Space.xs)
                }
            }
            .background(alignment: .topLeading) {
                AccessibilityStageMarker(identifier: "feed-preview-teaser")
            }
    }
}
