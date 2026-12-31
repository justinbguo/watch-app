import SwiftUI

struct FeedPostCard: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var router: SocialRouter
    let post: FeedPost
    /// Nil on the post's own page, where there is nothing further to open.
    var onOpen: (() -> Void)? = nil
    var onComment: () -> Void = {}

    @State private var likeBursts = 0

    private var isMine: Bool { post.authorID == appState.profile.id }

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            HStack(alignment: .center, spacing: AppTheme.Space.sm) {
                Button {
                    Haptics.lightImpact()
                    router.open(.collector(post.authorID))
                } label: {
                    HStack(alignment: .center, spacing: AppTheme.Space.sm) {
                        CollectorAvatar(name: post.resolvedAuthorName, collectorID: post.authorID, size: 32)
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
                    }
                    .frame(minHeight: AppTheme.TapTarget.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(QuietButtonStyle())
                .accessibilityHint("Opens their profile")
                .accessibilityIdentifier("feed-author-\(post.resolvedHandle)")
                if let ratingLabel = post.ratingLabel {
                    HStack(spacing: AppTheme.Space.xxs) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 13, weight: .semibold))
                        Text(ratingLabel)
                            .font(AppTheme.Typography.mono(size: 18, weight: .medium))
                            .monospacedDigit()
                            .tracking(AppTheme.Tracking.numeric)
                    }
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .fixedSize()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Rating \(ratingLabel) out of 10")
                }
                BareHeaderIconButton(
                    systemImage: "ellipsis",
                    accessibilityID: "feed-post-menu-\(post.resolvedHandle)",
                    accessibilityLabel: "Post options",
                    action: {
                        router.menu = SocialMenu(
                            target: ReportTarget(type: .post, id: post.id),
                            author: MessageCollector(post: post),
                            isMine: isMine
                        )
                    }
                )
            }

            if let onOpen {
                // Not a Button: that would open the post on the first of two taps.
                watch
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2, perform: likeFromDoubleTap)
                    .onTapGesture {
                        Haptics.lightImpact()
                        onOpen()
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { onOpen() }
                    .accessibilityLabel("Open \(post.resolvedAuthorName)'s \(post.resolvedWatchName) post")
                    .accessibilityIdentifier("feed-post-\(post.resolvedHandle)")
            } else {
                watch
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2, perform: likeFromDoubleTap)
            }

            if let caption = post.description, !caption.isEmpty {
                MentionText(caption)
                    .font(AppTheme.Typography.feedCaption)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
                    .onTapGesture { onOpen?() }
            }

            HStack(spacing: AppTheme.Space.sm) {
                Button {
                    Haptics.lightImpact()
                    try? appState.toggleLike(postID: post.id)
                } label: {
                    HStack(spacing: AppTheme.Space.xs) {
                        Image(systemName: post.likedByMe ? "heart.fill" : "heart")
                            .font(.system(size: 16, weight: .semibold))
                            .offset(ButtonGlyph.opticalOffset(for: post.likedByMe ? "heart.fill" : "heart"))
                        Text("\(post.likeCount)")
                            .monospacedDigit()
                    }
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(post.likedByMe ? AppTheme.Color.accent : AppTheme.Color.textSecondary)
                    .frame(minHeight: AppTheme.TapTarget.minimum)
                }
                .buttonStyle(QuietButtonStyle())
                .accessibilityIdentifier("feed-like-\(post.id.uuidString)")
                .accessibilityLabel(post.likedByMe ? "Unlike" : "Like")

                Button {
                    Haptics.lightImpact()
                    onComment()
                } label: {
                    HStack(spacing: AppTheme.Space.xs) {
                        Image(systemName: "text.bubble")
                            .font(.system(size: 16, weight: .semibold))
                        Text("\(commentCount)")
                            .monospacedDigit()
                    }
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .frame(minHeight: AppTheme.TapTarget.minimum)
                }
                .buttonStyle(QuietButtonStyle())
                .accessibilityIdentifier("feed-comment-\(post.resolvedHandle)")
                .accessibilityLabel("Comment")
                .accessibilityValue("\(commentCount)")

                if !isMine {
                    FeedMessageButton(
                        accessibilityID: "feed-message-\(post.resolvedHandle)",
                        accessibilityLabel: "Message \(post.resolvedAuthorName)",
                        action: { router.message(MessageCollector(post: post), appState: appState) }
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

    /// Only ever likes. The heart button is the way to unlike.
    private func likeFromDoubleTap() {
        Haptics.mediumImpact()
        likeBursts += 1
        guard !post.likedByMe else { return }
        try? appState.toggleLike(postID: post.id)
    }

    private var commentCount: Int { appState.commentCount(for: post.id) }

    private var watch: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            WristShotArtworkView(
                photoData: post.photoPath.flatMap { appState.photoData(for: $0) },
                artwork: WatchArtworkView(post: post, watch: appState.ownWatch(for: post))
            )
            .overlay { LikeBurst(trigger: likeBursts, isOnPhoto: post.photoPath != nil) }
            Text(post.resolvedWatchName)
                .font(AppTheme.Typography.title3)
                .tracking(AppTheme.Tracking.title)
                .foregroundStyle(AppTheme.Color.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static let ageFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter
    }()

    private func relativeTime(_ date: Date) -> String {
        if Date().timeIntervalSince(date) < 60 { return "Just now" }
        return Self.ageFormatter.localizedString(for: date, relativeTo: Date())
    }
}

/// The heart that answers a double tap.
private struct LikeBurst: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let trigger: Int
    let isOnPhoto: Bool

    private struct Frame {
        var scale = 0.95
        var opacity = 0.0
    }

    var body: some View {
        Image(systemName: "heart.fill")
            .font(.system(size: AppTheme.Layout.likeBurstGlyph, weight: .semibold))
            .foregroundStyle(isOnPhoto ? Color.white : AppTheme.Color.accent)
            .shadow(color: .black.opacity(0.22), radius: 12, y: 4)
            .keyframeAnimator(initialValue: Frame(), trigger: trigger) { heart, frame in
                heart
                    .scaleEffect(reduceMotion ? 1 : frame.scale)
                    .opacity(frame.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(1, duration: 0.08)
                    LinearKeyframe(1, duration: 0.47)
                    LinearKeyframe(0, duration: 0.2)
                }
                KeyframeTrack(\.scale) {
                    SpringKeyframe(1.12, duration: 0.18)
                    SpringKeyframe(1, duration: 0.2)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Compact Feed Message control: ~32 pt Hairline Ghost capsule, bare icon, no green tint.
struct FeedMessageButton: View {
    var accessibilityID: String
    var accessibilityLabel: String
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.lightImpact()
            action()
        } label: {
            HairlineGhostLabel(
                content: .iconAndText(icon: "bubble.left", title: "Message"),
                size: .compact
            )
            .padding(.horizontal, AppTheme.HairlineGhost.compactHorizontalPadding)
            .frame(minHeight: AppTheme.TapTarget.feedMessage)
        }
        .buttonStyle(HairlineGhostButtonStyle(shape: .capsule, expandsHitTarget: true))
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier(accessibilityID)
    }
}
