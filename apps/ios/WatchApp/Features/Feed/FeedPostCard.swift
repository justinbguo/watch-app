import SwiftUI

struct FeedPostCard: View {
    @EnvironmentObject private var appState: AppState
    let post: FeedPost
    var onMenu: () -> Void

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                HStack(alignment: .top, spacing: Tokens.Space.sm) {
                    avatar
                    VStack(alignment: .leading, spacing: 2) {
                        Text(post.resolvedAuthorName)
                            .font(Tokens.Typography.headline)
                            .foregroundStyle(Tokens.Color.textPrimary)
                        Text(post.resolvedHandle)
                            .font(Tokens.Typography.caption)
                            .foregroundStyle(Tokens.Color.textSecondary)
                    }
                    Spacer()
                    Text(post.ratingLabel)
                        .font(Tokens.Typography.title3.monospacedDigit())
                        .foregroundStyle(Tokens.Color.textPrimary)
                        .accessibilityLabel("Rating \(post.ratingLabel) out of 10")
                    Button(action: onMenu) {
                        Image(systemName: "ellipsis")
                            .font(Tokens.Typography.headline)
                            .foregroundStyle(Tokens.Color.textSecondary)
                            .frame(width: Tokens.TapTarget.minimum, height: Tokens.TapTarget.minimum)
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
                    .font(Tokens.Typography.title3)
                    .foregroundStyle(Tokens.Color.textPrimary)
                Text(post.description ?? "")
                    .font(Tokens.Typography.body)
                    .foregroundStyle(Tokens.Color.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack {
                    Button {
                        Haptics.lightImpact()
                        try? appState.toggleLike(postID: post.id)
                    } label: {
                        HStack(spacing: Tokens.Space.xs) {
                            Image(systemName: post.likedByMe ? "heart.fill" : "heart")
                            Text("\(post.likeCount)")
                                .monospacedDigit()
                        }
                        .font(Tokens.Typography.callout)
                        .foregroundStyle(post.likedByMe ? Tokens.Color.accent : Tokens.Color.textSecondary)
                        .frame(minHeight: Tokens.TapTarget.minimum)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("feed-like-\(post.id.uuidString)")
                    .accessibilityLabel(post.likedByMe ? "Unlike" : "Like")

                    Spacer()
                    Text(relativeTime(post.createdAt))
                        .font(Tokens.Typography.caption)
                        .foregroundStyle(Tokens.Color.textSecondary)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var avatar: some View {
        Text(String(post.resolvedAuthorName.prefix(1)))
            .font(Tokens.Typography.headline)
            .foregroundStyle(Tokens.Color.textPrimary)
            .frame(width: 36, height: 36)
            .background(Tokens.Color.accentMuted)
            .clipShape(Circle())
    }

    private func relativeTime(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
