import SwiftUI

/// Public profile. It never shows prices or collection value.
struct CollectorProfileView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var router: SocialRouter
    let collectorID: UUID

    @State private var section: ProfileSection = .posts

    private enum ProfileSection: String, CaseIterable, Identifiable {
        case posts = "Posts"
        case collection = "Collection"

        var id: String { rawValue }
    }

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
                case .posts: posts(profile)
                case .collection: collection(profile)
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
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            HStack(spacing: AppTheme.Space.md) {
                CollectorAvatar(
                    name: profile.collector.resolvedDisplayName,
                    size: AppTheme.Layout.collectorProfileAvatar
                )
                VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                    Text(profile.collector.resolvedDisplayName)
                        .font(AppTheme.Typography.title)
                        .tracking(AppTheme.Tracking.title)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(2)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("collector-name")
                    Text(profile.collector.resolvedHandle)
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .lineLimit(1)
                        .accessibilityIdentifier("collector-handle")
                }
            }

            if let bio = profile.bio, !bio.isEmpty {
                MentionText(bio)
                    .font(AppTheme.Typography.feedCaption)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: AppTheme.Space.md) {
                stat(allPosts.count, singular: "post", plural: "posts")
                stat(profile.watches.count, singular: "watch", plural: "watches")
            }

            if isMe {
                SecondaryButton(title: "Edit Profile", systemImage: "pencil", accessibilityID: "collector-edit") {
                    router.profileSheet = .editProfile
                }
            } else {
                SecondaryButton(title: "Message", systemImage: "bubble.left", accessibilityID: "collector-message") {
                    router.message(profile.collector, appState: appState)
                }
            }
        }
    }

    private func stat(_ count: Int, singular: String, plural: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.xxs) {
            Text("\(count)")
                .font(AppTheme.Typography.mono(size: 16, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(AppTheme.Color.textPrimary)
            Text(count == 1 ? singular : plural)
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func posts(_ profile: CollectorProfile) -> some View {
        if allPosts.isEmpty {
            note(isMe ? "Your posts will show up here." : "No posts yet.")
        } else {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                ForEach(visiblePosts) { post in
                    postRow(post)
                }
                if visiblePosts.count < allPosts.count {
                    note("Unlock the Feed to see more posts from \(profile.collector.resolvedDisplayName).")
                    SecondaryButton(title: "Invite friends", accessibilityID: "collector-unlock") {
                        router.showsInvite = true
                    }
                }
            }
        }
    }

    private func postRow(_ post: FeedPost) -> some View {
        Button {
            Haptics.lightImpact()
            router.open(.post(post.id))
        } label: {
            HStack(alignment: .top, spacing: AppTheme.Space.sm) {
                PostThumbnail(post: post, size: 72)
                VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                    Text(post.resolvedWatchName)
                        .font(AppTheme.Typography.headline)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(1)
                    if let caption = post.description, !caption.isEmpty {
                        Text(caption)
                            .font(AppTheme.Typography.feedMeta)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                    HStack(spacing: AppTheme.Space.sm) {
                        Label("\(post.likeCount)", systemImage: "heart")
                            .accessibilityLabel("\(post.likeCount) likes")
                        Label("\(appState.commentCount(for: post.id))", systemImage: "text.bubble")
                            .accessibilityLabel("\(appState.commentCount(for: post.id)) comments")
                        Text(CompactTime.label(for: post.createdAt))
                    }
                    .labelStyle(CompactCountLabelStyle())
                    .font(AppTheme.Typography.feedMeta)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(SoftEnamelTextButtonStyle())
        .accessibilityIdentifier("collector-post")
    }

    @ViewBuilder
    private func collection(_ profile: CollectorProfile) -> some View {
        if profile.watches.isEmpty {
            note(isMe ? "Watches you add show up here, without prices." : "No watches yet.")
        } else {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: AppTheme.Space.sm, alignment: .top), count: 2),
                spacing: AppTheme.Space.md
            ) {
                ForEach(profile.watches) { watch in
                    VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                        StudioWatchTile {
                            WatchArtworkView(
                                style: watch.artworkStyle,
                                reference: watch.reference,
                                brand: watch.brand,
                                model: watch.model,
                                presentation: .studio
                            )
                        }
                        Text(watch.title)
                            .font(AppTheme.Typography.editorialCardTitle)
                            .tracking(AppTheme.Tracking.tight)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .lineLimit(1)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("collector-watch")
                }
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(AppTheme.Typography.callout)
            .foregroundStyle(AppTheme.Color.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct CompactCountLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: AppTheme.Space.xxs) {
            configuration.icon
            configuration.title.monospacedDigit()
        }
    }
}
