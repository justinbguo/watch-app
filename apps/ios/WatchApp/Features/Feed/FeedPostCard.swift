import SwiftUI

struct FeedPostCard: View {
    @EnvironmentObject private var appState: AppState
    let post: FeedPost
    var onMenu: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            HStack(alignment: .top, spacing: AppTheme.Space.sm) {
                avatar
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
                .tracking(AppTheme.Tracking.headline)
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

                Spacer()
                Text(relativeTime(post.createdAt))
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }

            HairlineDivider()
        }
        .accessibilityElement(children: .contain)
    }

    private var avatar: some View {
        Text(String(post.resolvedAuthorName.prefix(1)))
            .font(AppTheme.Typography.headline)
            .foregroundStyle(AppTheme.Color.textPrimary)
            .frame(width: 36, height: 36)
            .background(AppTheme.Color.accentMuted)
            .clipShape(Circle())
    }

    private func relativeTime(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
