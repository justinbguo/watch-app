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
                    message: "Likes, comments, replies, and mentions show up here."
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

        return Button {
            Haptics.lightImpact()
            router.open(.post(notification.postID, commentID: notification.commentID))
        } label: {
            HStack(alignment: .top, spacing: AppTheme.Space.sm) {
                CollectorAvatar(name: notification.actor.resolvedDisplayName, size: 40)
                VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                    Text(headline(notification))
                        .font(AppTheme.Typography.inter(size: 15, weight: .regular, relativeTo: .callout))
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let comment {
                        Text(comment.body)
                            .font(AppTheme.Typography.feedMeta)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .lineLimit(2)
                    }
                    Text(CompactTime.label(for: notification.createdAt))
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: AppTheme.Space.xs)
                if let post {
                    PostThumbnail(post: post, size: AppTheme.Layout.notificationThumb)
                }
                UnreadBadgeDot()
                    .opacity(isUnread ? 1 : 0)
                    .frame(height: AppTheme.Layout.notificationThumb)
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.sm)
            .contentShape(Rectangle())
        }
        .buttonStyle(SoftEnamelTextButtonStyle())
        .accessibilityValue(isUnread ? "Unread" : "")
        .accessibilityIdentifier("notification-\(notification.kind.rawValue)")
    }

    private func headline(_ notification: FeedNotification) -> AttributedString {
        var name = AttributedString(notification.actor.resolvedDisplayName)
        name.font = AppTheme.Typography.inter(size: 15, weight: .semibold, relativeTo: .callout)
        return name + AttributedString(" \(notification.kind.action)")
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

/// Square post preview: the wrist shot when there is one, otherwise the watch.
struct PostThumbnail: View {
    @EnvironmentObject private var appState: AppState
    let post: FeedPost
    let size: CGFloat

    var body: some View {
        WatchArtworkView(
            style: post.artworkStyle ?? .generic,
            watchName: post.resolvedWatchName,
            photoData: post.photoPath.flatMap { appState.photoData(for: $0) },
            size: size
        )
        .background(AppTheme.Color.studioTile)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous))
    }
}
