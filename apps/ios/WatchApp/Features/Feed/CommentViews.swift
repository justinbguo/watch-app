import SwiftUI

struct CommentThreadView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let thread: CommentThread
    @Binding var isExpanded: Bool
    var highlightedID: UUID?
    var onReply: ((FeedComment) -> Void)?

    private var hiddenCount: Int {
        thread.replies.count - thread.visibleReplies(expanded: isExpanded).count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Layout.commentReplySpacing) {
            row(thread.root, avatarSize: AppTheme.Layout.commentAvatar)

            if !thread.replies.isEmpty {
                VStack(alignment: .leading, spacing: AppTheme.Layout.commentReplySpacing) {
                    ForEach(thread.visibleReplies(expanded: isExpanded)) { reply in
                        row(reply, avatarSize: AppTheme.Layout.commentReplyAvatar)
                    }
                    if hiddenCount > 0 {
                        Button {
                            Haptics.selection()
                            withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.morph, reduceMotion: reduceMotion)) {
                                isExpanded = true
                            }
                        } label: {
                            Text(hiddenCount == 1 ? "View 1 more reply" : "View \(hiddenCount) more replies")
                                .font(AppTheme.Typography.inter(size: 13, weight: .semibold, relativeTo: .caption))
                                .foregroundStyle(AppTheme.Color.textSecondary)
                                .commentActionTarget()
                        }
                        .buttonStyle(SoftEnamelTextButtonStyle())
                        .accessibilityIdentifier("comment-more-replies")
                    }
                }
                .padding(.leading, AppTheme.Layout.commentReplyIndent)
            }
        }
    }

    private func row(_ comment: FeedComment, avatarSize: CGFloat) -> some View {
        CommentRow(
            comment: comment,
            avatarSize: avatarSize,
            isHighlighted: highlightedID == comment.id,
            onReply: onReply.map { reply in { reply(comment) } }
        )
        .id(comment.id)
    }
}

struct CommentRow: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var router: SocialRouter
    let comment: FeedComment
    let avatarSize: CGFloat
    var isHighlighted = false
    var onReply: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: AppTheme.Space.sm) {
            Button(action: openAuthor) {
                CollectorAvatar(name: comment.author.resolvedDisplayName, size: avatarSize)
                    .contentShape(Circle().inset(by: (avatarSize - AppTheme.TapTarget.minimum) / 2))
            }
            .buttonStyle(SoftEnamelTextButtonStyle())
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                byline
                MentionText(comment.body)
                    .font(AppTheme.Typography.inter(size: 15, weight: .regular, relativeTo: .callout))
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("comment-body")
                actions
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                .fill(AppTheme.Color.accentMuted)
                .padding(-AppTheme.Space.xs)
                .opacity(isHighlighted ? 1 : 0)
        }
    }

    private var byline: some View {
        HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.xxs) {
            Button(action: openAuthor) {
                HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.xxs) {
                    Text(comment.author.resolvedDisplayName)
                        .font(AppTheme.Typography.inter(size: 14, weight: .semibold, relativeTo: .callout))
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .layoutPriority(1)
                    Text(comment.author.resolvedHandle)
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                .lineLimit(1)
                .contentShape(Rectangle().inset(by: -AppTheme.Space.xs))
            }
            .buttonStyle(SoftEnamelTextButtonStyle())
            .accessibilityIdentifier("comment-author-\(comment.author.resolvedHandle)")

            Text("· \(CompactTime.label(for: comment.createdAt))")
                .font(AppTheme.Typography.feedMeta)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .fixedSize()
        }
    }

    private var actions: some View {
        HStack(spacing: AppTheme.Space.md) {
            Button {
                Haptics.lightImpact()
                try? appState.toggleCommentLike(commentID: comment.id)
            } label: {
                HStack(spacing: AppTheme.Space.xxs) {
                    Image(systemName: comment.likedByMe ? "heart.fill" : "heart")
                        .font(.system(size: 13, weight: .semibold))
                    Text("\(comment.likeCount)")
                        .font(AppTheme.Typography.mono(size: 13, weight: .medium))
                        .monospacedDigit()
                }
                .foregroundStyle(comment.likedByMe ? AppTheme.Color.accent : AppTheme.Color.textSecondary)
                .commentActionTarget()
            }
            .buttonStyle(SoftEnamelTextButtonStyle())
            .accessibilityLabel(comment.likedByMe ? "Unlike comment" : "Like comment")
            .accessibilityValue("\(comment.likeCount)")
            .accessibilityIdentifier("comment-like-\(comment.author.resolvedHandle)")

            if let onReply {
                Button {
                    Haptics.lightImpact()
                    onReply()
                } label: {
                    Text("Reply")
                        .font(AppTheme.Typography.inter(size: 13, weight: .semibold, relativeTo: .caption))
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .commentActionTarget()
                }
                .buttonStyle(SoftEnamelTextButtonStyle())
                .accessibilityLabel("Reply to \(comment.author.resolvedDisplayName)")
                .accessibilityIdentifier("comment-reply-\(comment.author.resolvedHandle)")
            }

            Spacer(minLength: 0)

            Button {
                Haptics.lightImpact()
                router.menu = SocialMenu(
                    target: ReportTarget(type: .comment, id: comment.id),
                    author: comment.author,
                    isMine: comment.author.id == appState.profile.id
                )
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .commentActionTarget(alignment: .trailing)
            }
            .buttonStyle(SoftEnamelTextButtonStyle())
            .accessibilityLabel("Comment options")
            .accessibilityIdentifier("comment-menu-\(comment.author.resolvedHandle)")
        }
    }

    private func openAuthor() {
        Haptics.lightImpact()
        router.open(.collector(comment.author.id))
    }
}

private extension View {
    /// Keeps a 44 pt target without 44 pt of visual height between comments.
    func commentActionTarget(alignment: Alignment = .leading) -> some View {
        frame(minWidth: AppTheme.TapTarget.minimum, minHeight: AppTheme.TapTarget.minimum, alignment: alignment)
            .contentShape(Rectangle())
            .padding(.vertical, -AppTheme.Space.sm)
    }
}

/// Matching collectors above the composer while an `@username` is being typed.
struct MentionSuggestions: View {
    let collectors: [MessageCollector]
    var onSelect: (MessageCollector) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(collectors) { collector in
                Button {
                    Haptics.selection()
                    onSelect(collector)
                } label: {
                    HStack(spacing: AppTheme.Space.sm) {
                        CollectorAvatar(name: collector.resolvedDisplayName, size: 28)
                        Text(collector.resolvedDisplayName)
                            .font(AppTheme.Typography.inter(size: 15, weight: .semibold, relativeTo: .callout))
                            .foregroundStyle(AppTheme.Color.textPrimary)
                        Text(collector.resolvedHandle)
                            .font(AppTheme.Typography.feedMeta)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                        Spacer(minLength: 0)
                    }
                    .lineLimit(1)
                    .padding(.horizontal, AppTheme.Space.md)
                    .frame(minHeight: AppTheme.TapTarget.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(SoftEnamelTextButtonStyle())
                .accessibilityIdentifier("mention-suggestion-\(collector.resolvedHandle)")
            }
        }
        .padding(.top, AppTheme.Space.xs)
        .background(AppTheme.Color.canvas)
    }
}
