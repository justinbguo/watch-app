import SwiftUI

/// Public profile. It never shows a watch's price, and shows the collection total only if its owner does.
struct CollectorProfileView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var router: SocialRouter
    let collectorID: UUID

    @State private var section: ProfileSection = .collection

    private var isMe: Bool { collectorID == appState.profile.id }

    private var allPosts: [FeedPost] {
        appState.feedPosts.filter { $0.authorID == collectorID }
    }

    private var visiblePosts: [FeedPost] {
        appState.openablePosts.filter { $0.authorID == collectorID }
    }

    var body: some View {
        Group {
            if let profile = appState.collectorProfile(id: collectorID) {
                content(profile)
            } else {
                EmptyState(title: "Profile unavailable", message: "This collector is not on your feed.")
            }
        }
        .watchScreenBackground()
        .watchHidesTabBar()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .onAppear {
            appState.track("collector_profile_opened", properties: ["is_me": isMe ? "true" : "false"])
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "collector-profile")
        }
    }

    private func content(_ profile: CollectorProfile) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                header(profile)
                EditorialRailRow(
                    options: ProfileSection.allCases,
                    selection: $section,
                    title: \.rawValue,
                    accessibilityID: { "collector-tab-\($0.rawValue.lowercased())" }
                )
                switch section {
                case .collection:
                    watches(
                        profile.watches,
                        in: .collection,
                        empty: isMe ? "Watches you add show up here, without prices." : "No watches yet."
                    )
                case .wishlist:
                    watches(
                        profile.wishlist,
                        in: .wishlist,
                        empty: isMe ? "Watches you save show up here, without prices." : "No saved watches yet."
                    )
                case .posts: posts(profile)
                }
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.xs)
            .padding(.bottom, AppTheme.Space.xl)
        }
        .scrollIndicators(.hidden)
        .toolbar {
            if !isMe {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Haptics.lightImpact()
                        router.menu = SocialMenu(
                            target: ReportTarget(type: .profile, id: collectorID),
                            author: profile.collector,
                            isMine: false
                        )
                    } label: {
                        Image(systemName: "ellipsis")
                            .foregroundStyle(AppTheme.Color.textPrimary)
                    }
                    .accessibilityLabel("Profile options")
                    .accessibilityIdentifier("collector-menu")
                }
            }
        }
    }

    private func header(_ profile: CollectorProfile) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            CollectorIdentity(
                collector: profile.collector,
                bio: profile.bio,
                nameAccessibilityID: "collector-name",
                handleAccessibilityID: "collector-handle",
                showsProBadge: profile.isPaid || (isMe && appState.entitlementState.grantsPaidAccess)
            ) {
                if let cents = profile.collectionValueCents {
                    ProfileValue(cents: cents, accessibilityID: "collector-value")
                }
            }

            CollectorStats(collectorID: collectorID, wearingToday: profile.wearingToday, idPrefix: "collector")

            if isMe {
                SecondaryButton(title: "Edit Profile", systemImage: "pencil", accessibilityID: "collector-edit") {
                    router.profileSheet = .editProfile
                }
            } else {
                HStack(spacing: AppTheme.Space.sm) {
                    FollowButton(collector: profile.collector)
                    SecondaryButton(title: "Message", systemImage: "bubble.left", accessibilityID: "collector-message") {
                        router.message(profile.collector, appState: appState)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func posts(_ profile: CollectorProfile) -> some View {
        if allPosts.isEmpty {
            ProfileNote(isMe ? "Your posts will show up here." : "No posts yet.")
        } else {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                ForEach(visiblePosts) { post in
                    CollectorPostRow(post: post, onOpen: { router.open(.post(post.id)) })
                }
                if visiblePosts.count < allPosts.count {
                    ProfileNote("Unlock the Feed to see more posts from \(profile.collector.resolvedDisplayName).")
                    SecondaryButton(title: "Invite friends", accessibilityID: "collector-unlock") {
                        router.showsInvite = true
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func watches(_ watches: [CollectorWatch], in list: ProfileSection, empty: String) -> some View {
        if watches.isEmpty {
            ProfileNote(empty)
        } else {
            ProfileWatchGrid {
                ForEach(watches) { watch in
                    PublicWatchTile(watch: watch) {
                        router.open(.collectorWatch(watch, ownerID: collectorID, list: list))
                    }
                }
            }
        }
    }
}
