import SwiftUI

struct NotificationsView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var router: SocialRouter
    /// Rows that were unread on arrival keep their dot for this visit.
    @State private var unreadOnArrival: Set<UUID> = []

    var body: some View {
        Group {
            if appState.notifications.isEmpty {
                EmptyState(
                    title: "No notifications yet",
                    message: "Likes, comments, replies, mentions, and new followers show up here."
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(appState.notifications) { notification in
                            row(notification)
                        }
                    }
                    .padding(.vertical, AppTheme.Space.xs)
                }
                .scrollIndicators(.hidden)
            }
        }
        .watchScreenBackground()
        .watchHidesTabBar()
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .onAppear(perform: markRead)
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "notifications")
        }
    }

    private func row(_ notification: FeedNotification) -> some View {
        let post = appState.feedPosts.first { $0.id == notification.postID }
        let comment = notification.commentID.flatMap { id in appState.comments.first { $0.id == id } }
        let isUnread = unreadOnArrival.contains(notification.id)

        return HStack(alignment: .top, spacing: AppTheme.Space.sm) {
            Button { openActor(notification) } label: {
                CollectorAvatar(name: notification.actor.resolvedDisplayName, collectorID: notification.actor.id, size: 40)
            }
            .buttonStyle(QuietButtonStyle())
            // The name button already offers this to VoiceOver.
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.xs) {
                    Button { openActor(notification) } label: {
                        Text(notification.actor.resolvedDisplayName)
                            .font(AppTheme.Typography.inter(size: 15, weight: .semibold, relativeTo: .callout))
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .lineLimit(1)
                            .contentShape(Rectangle().inset(by: -AppTheme.Space.xs))
                    }
                    .buttonStyle(QuietButtonStyle())
                    .accessibilityHint("Opens profile")
                    .accessibilityIdentifier("notification-actor-\(notification.kind.rawValue)")
                    Text(CompactTime.label(for: notification.createdAt))
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .rowText()
                }
                Text(notification.kind.action)
                    .font(AppTheme.Typography.inter(size: 15, weight: .regular, relativeTo: .callout))
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .rowText()
                if let comment {
                    Text(comment.body)
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .lineLimit(2)
                        .rowText()
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: AppTheme.Space.xs)
            if let post {
                PostThumbnail(post: post, size: AppTheme.Layout.notificationThumb)
                    .rowText()
            }
            UnreadBadgeDot()
                .opacity(isUnread ? 1 : 0)
                .frame(height: AppTheme.Layout.notificationThumb)
                .rowText()
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.sm)
        // Behind the content, so the avatar and name keep their own taps.
        .background {
            Button { openSubject(notification) } label: {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(NotificationRowStyle())
            .accessibilityLabel(
                ["\(notification.actor.resolvedDisplayName) \(notification.kind.action)", comment?.body, CompactTime.label(for: notification.createdAt)]
                    .compactMap { $0 }
                    .joined(separator: ", ")
            )
            .accessibilityValue(isUnread ? "Unread" : "")
            .accessibilityIdentifier("notification-\(notification.kind.rawValue)")
        }
    }

    private func openActor(_ notification: FeedNotification) {
        Haptics.lightImpact()
        router.open(.collector(notification.actor.id))
    }

    private func openSubject(_ notification: FeedNotification) {
        guard let postID = notification.postID else { return openActor(notification) }
        Haptics.lightImpact()
        router.open(.post(postID, commentID: notification.commentID))
    }

    private func markRead() {
        let unread = appState.notifications.filter { !$0.isRead }.map(\.id)
        unreadOnArrival.formUnion(unread)
        appState.track("notifications_opened", properties: ["unread_count": "\(unread.count)"])
        if !unread.isEmpty {
            appState.markNotificationsRead()
        }
    }
}

private extension View {
    /// Lets taps reach the row button behind, which also speaks this text.
    func rowText() -> some View {
        allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct NotificationRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(AppTheme.Color.textPrimary.opacity(configuration.isPressed ? 0.05 : 0))
    }
}

/// Square post preview: the wrist shot when there is one, otherwise the watch.
struct PostThumbnail: View {
    @EnvironmentObject private var appState: AppState
    let post: FeedPost
    let size: CGFloat

    var body: some View {
        artwork
        .background(AppTheme.Color.studioTile)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous))
    }

    @ViewBuilder
    private var artwork: some View {
        if let photo = post.photoPath.flatMap({ appState.photoData(for: $0) }), let image = PhotoCache.image(from: photo) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
        } else {
            WatchArtworkView(post: post, watch: appState.ownWatch(for: post), size: size)
        }
    }
}
