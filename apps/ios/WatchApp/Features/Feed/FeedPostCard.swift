import SwiftUI

struct FeedPostCard: View {
    @EnvironmentObject private var appState: AppState
    let post: FeedPost
    var onMenu: () -> Void
    var onMessage: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            HStack(alignment: .top, spacing: AppTheme.Space.sm) {
                CollectorAvatar(name: post.resolvedAuthorName, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(post.resolvedAuthorName)
                        .font(AppTheme.Typography.headline)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                    Text(post.resolvedHandle)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                Spacer()
                Text(post.ratingLabel)
                    .font(AppTheme.Typography.mono(size: 20, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityLabel("Rating \(post.ratingLabel) out of 10")
                Button(action: onMenu) {
                    Image(systemName: "ellipsis")
                        .font(AppTheme.Typography.headline)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("feed-post-menu-\(post.resolvedHandle)")
                .accessibilityLabel("Post options")
            }

            WristShotArtworkView(
                style: post.artworkStyle ?? .generic,
                photoData: post.photoPath.flatMap { appState.photoData(for: $0) },
                watchName: post.resolvedWatchName
            )

            Text(post.resolvedWatchName)
                .font(AppTheme.Typography.title3)
                .tracking(AppTheme.Tracking.title)
                .foregroundStyle(AppTheme.Color.textPrimary)
            Text(post.description ?? "")
                .font(AppTheme.Typography.body)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button {
                    Haptics.lightImpact()
                    try? appState.toggleLike(postID: post.id)
                } label: {
                    HStack(spacing: AppTheme.Space.xs) {
                        Image(systemName: post.likedByMe ? "heart.fill" : "heart")
                        Text("\(post.likeCount)")
                            .monospacedDigit()
                    }
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(post.likedByMe ? AppTheme.Color.accent : AppTheme.Color.textSecondary)
                    .frame(minHeight: AppTheme.TapTarget.minimum)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("feed-like-\(post.id.uuidString)")
                .accessibilityLabel(post.likedByMe ? "Unlike" : "Like")

                if let onMessage {
                    Button {
                        Haptics.lightImpact()
                        onMessage()
                    } label: {
                        HStack(spacing: AppTheme.Space.xs) {
                            Image(systemName: "bubble.left")
                            Text("Message")
                        }
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .frame(minHeight: AppTheme.TapTarget.minimum)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("feed-message-\(post.resolvedHandle)")
                    .accessibilityLabel("Message \(post.resolvedAuthorName)")
                }

                Spacer()
                Text(relativeTime(post.createdAt))
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }

            HairlineDivider()
        }
        .accessibilityElement(children: .contain)
    }

    private func relativeTime(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
