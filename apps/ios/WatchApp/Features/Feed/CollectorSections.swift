import SwiftUI

/// Tabs on the Profile tab and on public profiles.
enum ProfileSection: String, CaseIterable, Identifiable {
    case collection = "Collection"
    case wishlist = "Wishlist"
    case posts = "Posts"

    var id: String { rawValue }
}

/// Avatar, name, handle, and bio at the top of a profile.
struct CollectorIdentity<Trailing: View>: View {
    let collector: MessageCollector
    var bio: String?
    var nameAccessibilityID: String
    var handleAccessibilityID: String
    var showsProBadge: Bool = false
    @ViewBuilder var trailing: Trailing

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            HStack(spacing: 0) {
                HStack(spacing: AppTheme.Space.md) {
                    CollectorAvatar(
                        name: collector.resolvedDisplayName,
                        collectorID: collector.id,
                        size: AppTheme.Layout.collectorProfileAvatar
                    )
                    VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                        Text(collector.resolvedDisplayName)
                            .font(AppTheme.Typography.title)
                            .tracking(AppTheme.Tracking.title)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .lineLimit(2)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier(nameAccessibilityID)
                        HStack(spacing: AppTheme.Space.xs) {
                            Text(collector.resolvedHandle)
                                .font(AppTheme.Typography.callout)
                                .foregroundStyle(AppTheme.Color.textSecondary)
                                .lineLimit(1)
                                .accessibilityIdentifier(handleAccessibilityID)
                            if showsProBadge {
                                Text("Pro")
                                    .font(AppTheme.Typography.caption)
                                    .foregroundStyle(AppTheme.Color.textSecondary)
                                    .accessibilityLabel("Pro")
                                    .accessibilityIdentifier("profile-pro-badge")
                            }
                        }
                    }
                }
                Spacer(minLength: AppTheme.Space.xs)
                trailing
            }

            if let bio, !bio.isEmpty {
                MentionText(bio)
                    .font(AppTheme.Typography.feedCaption)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Rank and posts over followers and following, beside today's watch.
struct CollectorStats: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var router: SocialRouter
    @Environment(\.tabSelection) private var tabSelection
    let collectorID: UUID
    var wearingToday: CollectorWatch?
    var idPrefix: String

    private var isMe: Bool { collectorID == appState.profile.id }

    var body: some View {
        let rank = appState.leaderboard().first { $0.id == collectorID }?.rank
        let postCount = appState.feedPosts.reduce(0) { $0 + ($1.authorID == collectorID ? 1 : 0) }
        HStack(spacing: AppTheme.Space.xs) {
            VStack(spacing: AppTheme.Space.xs) {
                Button {
                    Haptics.lightImpact()
                    tabSelection?.select(.leaderboard)
                } label: {
                    StatTile(value: rank.map { "#\($0)" } ?? "–", unit: rank == nil ? "not ranked" : "in the U.S.")
                }
                .buttonStyle(QuietButtonStyle())
                .accessibilityIdentifier("\(idPrefix)-rank")
                follows(.followers)
            }
            VStack(spacing: AppTheme.Space.xs) {
                StatTile(value: "\(postCount)", unit: postCount == 1 ? "post" : "posts")
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("\(idPrefix)-post-count")
                follows(.following)
            }
            wearing
        }
        .fixedSize(horizontal: false, vertical: true)
        // Room for the Today heading, which sits above its box.
        .padding(.top, AppTheme.Space.lg)
    }

    private func follows(_ kind: FollowListKind) -> some View {
        let count = appState.followList(kind, of: collectorID).count
        return Button {
            Haptics.lightImpact()
            router.open(.follows(collectorID, kind))
        } label: {
            StatTile(
                value: "\(count)",
                unit: kind == .followers && count == 1 ? "follower" : kind.rawValue.lowercased()
            )
        }
        .buttonStyle(QuietButtonStyle())
        .accessibilityIdentifier("\(idPrefix)-\(kind.rawValue.lowercased())")
    }

    @ViewBuilder
    private var wearing: some View {
        if let watch = wearingToday {
            Button {
                Haptics.lightImpact()
                if isMe, let mine = appState.todaysWear?.watch {
                    router.open(.watch(mine))
                } else {
                    router.open(.collectorWatch(watch, ownerID: collectorID, list: .collection))
                }
            } label: {
                todayTile(
                    gradient: AppTheme.TodayGradient.colors(for: watch.reference ?? watch.title),
                    photo: wristShot
                ) {
                    WatchArtworkView(collectorWatch: watch, presentation: .studio)
                }
            }
            .buttonStyle(QuietButtonStyle())
            .accessibilityLabel("Wearing today, \(watch.title)")
            .accessibilityIdentifier("\(idPrefix)-wearing")
        } else if isMe {
            Button {
                Haptics.lightImpact()
                appState.track("profile_wrist_check_tapped")
                // A wrist check needs a watch, so an empty collection adds one first.
                if appState.watches.isEmpty {
                    router.showsAddWatch = true
                } else {
                    router.showsLogWear = true
                }
            } label: {
                todayTile {
                    VStack(spacing: AppTheme.Space.xs) {
                        Image(systemName: "camera")
                            .font(.system(size: 22, weight: .medium))
                        Text("Log a wrist check")
                            .font(AppTheme.Typography.hairlineGhost)
                            .multilineTextAlignment(.center)
                    }
                    .foregroundStyle(AppTheme.Color.textPrimary)
                }
            }
            .buttonStyle(QuietButtonStyle())
            .accessibilityLabel("Log a wrist check")
            .accessibilityIdentifier("\(idPrefix)-log-wear")
        } else {
            todayTile {
                Text("No wrist check today")
                    .font(AppTheme.Typography.feedMeta)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("\(idPrefix)-no-wear")
            }
        }
    }

    private var wristShot: UIImage? {
        guard isMe, let path = appState.todaysWear?.entry.photoPath else { return nil }
        return appState.photoData(for: path).flatMap(PhotoCache.image(from:))
    }

    /// The overlay keeps the artwork from setting the row's height.
    private func todayTile<Content: View>(
        gradient: [Color] = [AppTheme.Color.surface],
        photo: UIImage? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let content = content()
        let shape = RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
        return shape
            .fill(LinearGradient(colors: gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                if let photo {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                } else {
                    content.padding(AppTheme.Space.xs)
                }
            }
            .clipShape(shape)
            .contentShape(shape)
            .overlay(alignment: .topLeading) {
                Text("Today")
                    .font(AppTheme.Typography.inter(size: 15, weight: .semibold, relativeTo: .callout))
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .fixedSize()
                    .alignmentGuide(.top) { $0[.bottom] + AppTheme.Space.xs }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct StatTile: View {
    let value: String
    let unit: String

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            Text(value)
                .font(AppTheme.Typography.inter(size: 28, weight: .medium, relativeTo: .title2))
                .monospacedDigit()
                .foregroundStyle(AppTheme.Color.textPrimary)
            Spacer(minLength: 0)
            Text(unit)
                .font(AppTheme.Typography.feedMeta)
                .foregroundStyle(AppTheme.Color.textSecondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(AppTheme.Space.sm)
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
        .background(
            AppTheme.Color.surface,
            in: RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
        )
        .contentShape(Rectangle())
    }
}

struct FollowButton: View {
    enum Size {
        case full
        case compact
    }

    @EnvironmentObject private var appState: AppState
    let collector: MessageCollector
    var size: Size = .full

    private var isFollowing: Bool { appState.isFollowing(collector.id) }

    var body: some View {
        button
            .accessibilityLabel("\(isFollowing ? "Unfollow" : "Follow") \(collector.resolvedDisplayName)")
    }

    @ViewBuilder
    private var button: some View {
        switch (size, isFollowing) {
        case (.full, false):
            PrimaryButton(title: "Follow", accessibilityID: "collector-follow", action: toggle)
        case (.full, true):
            SecondaryButton(title: "Following", systemImage: "checkmark", accessibilityID: "collector-follow", action: toggle)
        case (.compact, false):
            CompactHeaderPillButton(
                title: "Follow",
                accessibilityID: "follow-\(collector.resolvedHandle)",
                accessibilityLabel: "Follow",
                action: toggle
            )
        case (.compact, true):
            CompactGhostButton(
                title: "Following",
                accessibilityID: "follow-\(collector.resolvedHandle)",
                action: toggle
            )
        }
    }

    private func toggle() {
        try? appState.setFollowing(collector.id, !isFollowing)
    }
}

/// Post summary on a profile. `onMenu` adds the options button on your own posts.
struct CollectorPostRow: View {
    @EnvironmentObject private var appState: AppState
    let post: FeedPost
    var onOpen: () -> Void
    var onMenu: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Button {
                Haptics.lightImpact()
                onOpen()
            } label: {
                summary
            }
            .buttonStyle(QuietButtonStyle())
            .accessibilityIdentifier("collector-post")

            if let onMenu {
                BareHeaderIconButton(
                    systemImage: "ellipsis",
                    accessibilityID: "profile-post-menu",
                    accessibilityLabel: "Post options",
                    foreground: AppTheme.Color.textSecondary,
                    action: onMenu
                )
            }
        }
    }

    private var summary: some View {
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
}

struct ProfileWatchGrid<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: AppTheme.Space.sm, alignment: .top), count: 2),
            spacing: AppTheme.Space.md
        ) {
            content
        }
    }
}

/// A watch on a public profile. It never carries a price.
struct PublicWatchTile: View {
    let watch: CollectorWatch
    var onOpen: () -> Void

    var body: some View {
        Button {
            Haptics.lightImpact()
            onOpen()
        } label: {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                StudioWatchTile {
                    WatchArtworkView(collectorWatch: watch, presentation: .studio)
                }
                Text(watch.title)
                    .font(AppTheme.Typography.editorialCardTitle)
                    .tracking(AppTheme.Tracking.tight)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(QuietButtonStyle())
        .accessibilityLabel(watch.title)
        .accessibilityIdentifier("collector-watch")
    }
}

struct ProfileNote: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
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

/// Collection total beside the name. The value is a placeholder until a licensed price source ships.
struct ProfileValue: View {
    let cents: Int?
    var isHidden = false
    var accessibilityID: String
    var accessibilityName: String? = nil

    var body: some View {
        VStack(alignment: .trailing, spacing: AppTheme.Space.xxs) {
            Group {
                if let cents {
                    MoneyText(
                        cents: cents,
                        font: AppTheme.Typography.inter(size: 25, weight: .medium, relativeTo: .title3),
                        color: AppTheme.Color.accent,
                        accessibilityName: accessibilityName
                    )
                } else {
                    Text(WatchValueCopy.none).font(AppTheme.Typography.callout)
                }
            }
                .lineLimit(1)
                .accessibilityIdentifier(accessibilityID)
            HStack(spacing: AppTheme.Space.xxs) {
                if isHidden {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .accessibilityLabel("Hidden from others")
                }
                Text("Collection value")
            }
            .font(AppTheme.Typography.feedMeta)
            .foregroundStyle(AppTheme.Color.textSecondary)
        }
        .fixedSize()
    }
}
