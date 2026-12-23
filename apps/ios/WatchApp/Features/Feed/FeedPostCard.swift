import SwiftUI

struct FeedPostCard: View {
    @EnvironmentObject private var appState: AppState
    let post: FeedPost
    var onMenu: () -> Void
    var onMessage: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            HStack(alignment: .center, spacing: AppTheme.Space.sm) {
                CollectorAvatar(name: post.resolvedAuthorName, size: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text(post.resolvedAuthorName)
                        .font(AppTheme.Typography.headline)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(1)
                    Text(post.resolvedHandle)
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: AppTheme.Space.xs)
                Text(post.ratingLabel)
                    .font(AppTheme.Typography.mono(size: 18, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityLabel("Rating \(post.ratingLabel) out of 10")
                BareHeaderIconButton(
                    systemImage: "ellipsis",
                    accessibilityID: "feed-post-menu-\(post.resolvedHandle)",
                    accessibilityLabel: "Post options",
                    action: onMenu
                )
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
                .font(AppTheme.Typography.feedCaption)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button {
                    Haptics.lightImpact()
                    try? appState.toggleLike(postID: post.id)
                } label: {
                    HStack(spacing: AppTheme.Space.xs) {
                        Image(systemName: post.likedByMe ? "heart.fill" : "heart")
                            .font(.system(size: 16, weight: .semibold))
                            .offset(SoftEnamelGlyph.opticalOffset(for: post.likedByMe ? "heart.fill" : "heart"))
                        Text("\(post.likeCount)")
                            .monospacedDigit()
                    }
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(post.likedByMe ? AppTheme.Color.accent : AppTheme.Color.textSecondary)
                    .frame(minHeight: AppTheme.TapTarget.minimum)
                }
                .buttonStyle(SoftEnamelTextButtonStyle())
                .accessibilityIdentifier("feed-like-\(post.id.uuidString)")
                .accessibilityLabel(post.likedByMe ? "Unlike" : "Like")

                if let onMessage {
                    FeedMessageButton(
                        accessibilityID: "feed-message-\(post.resolvedHandle)",
                        accessibilityLabel: "Message \(post.resolvedAuthorName)",
                        action: onMessage
                    )
                }

                Spacer()
                Text(relativeTime(post.createdAt))
                    .font(AppTheme.Typography.feedMeta)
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

/// Compact Feed Message control: ~35 pt porcelain capsule, bare icon, no green tint.
struct FeedMessageButton: View {
    var accessibilityID: String
    var accessibilityLabel: String
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.lightImpact()
            action()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "bubble.left")
                    .font(.system(size: 12, weight: .semibold))
                    .offset(SoftEnamelGlyph.opticalOffset(for: "bubble.left"))
                Text("Message")
                    .font(AppTheme.Typography.captionEmphasis)
                    .tracking(AppTheme.Tracking.tight)
            }
            .foregroundStyle(AppTheme.Color.textSecondary)
            .padding(.horizontal, 10)
            .frame(minHeight: AppTheme.TapTarget.feedMessage)
            .background(AppTheme.Color.surfaceSecondary)
            .clipShape(Capsule())
            .frame(minHeight: AppTheme.TapTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(SoftEnamelTextButtonStyle())
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier(accessibilityID)
    }
}
