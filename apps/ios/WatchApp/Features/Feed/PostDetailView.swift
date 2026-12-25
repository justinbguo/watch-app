import SwiftUI

struct PostDetailView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var router: SocialRouter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let postID: UUID
    var targetCommentID: UUID?
    var startsComment = false

    @State private var draft = ""
    @State private var replyTarget: FeedComment?
    @State private var expandedThreads: Set<UUID> = []
    @State private var highlightedID: UUID?
    @State private var scrollTarget: UUID?
    @State private var didStart = false
    @State private var errorMessage: String?
    @FocusState private var isComposerFocused: Bool

    private var post: FeedPost? {
        appState.openablePosts.first { $0.id == postID }
    }

    private var commentsAnchor: UUID { postID }

    private var threads: [CommentThread] {
        appState.commentThreads(for: postID)
    }

    var body: some View {
        Group {
            if let post {
                detail(post)
            } else if appState.feedPosts.contains(where: { $0.id == postID }) {
                EmptyState(
                    title: "This post is locked",
                    message: CollectorPassTray.subtitle,
                    actionTitle: "Invite friends",
                    actionAccessibilityID: "post-detail-locked-invite",
                    action: { router.showsInvite = true }
                )
            } else {
                EmptyState(title: "Post unavailable", message: "This post is no longer in your feed.")
            }
        }
        .watchScreenBackground()
        .watchHidesTabBar()
        .navigationTitle("Post")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "post-detail")
        }
    }

    private func detail(_ post: FeedPost) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                    FeedPostCard(post: post, onComment: { isComposerFocused = appState.canComment(on: post) })
                    commentSection(post)
                }
                .padding(.horizontal, AppTheme.Space.md)
                .padding(.top, AppTheme.Space.sm)
                .padding(.bottom, AppTheme.Space.lg)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: scrollTarget) { _, target in
                guard let target else { return }
                withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.morph, reduceMotion: reduceMotion)) {
                    proxy.scrollTo(target, anchor: target == commentsAnchor ? .top : .center)
                }
                scrollTarget = nil
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            footer(post)
        }
        .task { await start(post) }
    }

    private func commentSection(_ post: FeedPost) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Layout.commentThreadSpacing) {
            Text("Comments")
                .font(AppTheme.Typography.headline)
                .tracking(AppTheme.Tracking.headline)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .id(commentsAnchor)

            if threads.isEmpty {
                Text(appState.canComment(on: post) ? "No comments yet. Start the conversation." : "No comments yet.")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .accessibilityIdentifier("comments-empty")
            }

            ForEach(threads) { thread in
                CommentThreadView(
                    thread: thread,
                    isExpanded: Binding(
                        get: { expandedThreads.contains(thread.id) },
                        set: { expanded in
                            if expanded { expandedThreads.insert(thread.id) } else { expandedThreads.remove(thread.id) }
                        }
                    ),
                    highlightedID: highlightedID,
                    onReply: appState.canComment(on: post) ? { startReply(to: $0) } : nil
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func footer(_ post: FeedPost) -> some View {
        if appState.canComment(on: post) {
            composer(post)
        } else {
            SecondaryButton(title: "Invite friends to comment", accessibilityID: "post-detail-unlock") {
                router.showsInvite = true
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.xs)
            .background(AppTheme.Color.canvas)
        }
    }

    private func composer(_ post: FeedPost) -> some View {
        let suggestions = Mentions.suggestions(
            for: draft,
            from: appState.otherCollectors,
            participants: Set(threads.flatMap { [$0.root] + $0.replies }.map(\.author.id) + [post.authorID])
        )
        let remaining = FeedComment.characterLimit - draft.count

        return VStack(spacing: 0) {
            if !suggestions.isEmpty {
                MentionSuggestions(collectors: suggestions) { collector in
                    draft = Mentions.completing(draft, with: collector.resolvedHandle)
                }
            } else if let replyTarget {
                HStack(spacing: AppTheme.Space.xxs) {
                    Text("Replying to \(replyTarget.author.resolvedHandle)")
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .lineLimit(1)
                        .accessibilityIdentifier("comment-reply-banner")
                    Spacer(minLength: 0)
                    BareHeaderIconButton(
                        systemImage: "xmark",
                        accessibilityID: "comment-reply-cancel",
                        accessibilityLabel: "Cancel reply",
                        foreground: AppTheme.Color.textSecondary,
                        glyphSize: 13,
                        action: cancelReply
                    )
                }
                .padding(.leading, AppTheme.Space.md)
                .padding(.trailing, AppTheme.Space.xs)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(AppTheme.Typography.feedMeta)
                    .foregroundStyle(AppTheme.Color.negative)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, AppTheme.Space.md)
            } else if remaining <= 50 {
                Text("\(remaining) left")
                    .font(AppTheme.Typography.mono(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.horizontal, AppTheme.Space.md)
            }

            MessageComposerBar(
                text: $draft,
                placeholder: "Add a comment",
                inputAccessibilityID: "comment-composer-input",
                sendAccessibilityID: "comment-composer-send",
                focus: $isComposerFocused,
                onSend: send
            )
        }
        .background(AppTheme.Color.canvas)
        .onChange(of: draft) { _, newValue in
            errorMessage = nil
            if newValue.count > FeedComment.characterLimit {
                draft = String(newValue.prefix(FeedComment.characterLimit))
            }
        }
    }

    private func start(_ post: FeedPost) async {
        guard !didStart else { return }
        didStart = true
        appState.track("post_opened", properties: ["post_id": postID.uuidString])

        if let targetCommentID {
            reveal(targetCommentID)
            // The push animation has to finish before the scroll view has its final size.
            try? await Task.sleep(for: .milliseconds(450))
            scrollTarget = targetCommentID
            highlightedID = targetCommentID
            try? await Task.sleep(for: .milliseconds(1_600))
            withAnimation(AppTheme.Motion.editorial) { highlightedID = nil }
        } else if startsComment, appState.canComment(on: post) {
            try? await Task.sleep(for: .milliseconds(450))
            isComposerFocused = true
            // Without this the keyboard leaves only the photo in view.
            try? await Task.sleep(for: .milliseconds(300))
            scrollTarget = commentsAnchor
        }
    }

    private func reveal(_ commentID: UUID) {
        if let thread = threads.first(where: { $0.replies.contains { $0.id == commentID } }) {
            expandedThreads.insert(thread.id)
        }
    }

    private func startReply(to comment: FeedComment) {
        clearReplyMention()
        replyTarget = comment
        if comment.author.id != appState.profile.id {
            draft = "\(comment.author.resolvedHandle) \(draft)"
        }
        isComposerFocused = true
        scrollTarget = comment.id
    }

    private func cancelReply() {
        clearReplyMention()
        replyTarget = nil
    }

    private func clearReplyMention() {
        guard let replyTarget else { return }
        let prefix = "\(replyTarget.author.resolvedHandle) "
        if draft.hasPrefix(prefix) {
            draft.removeFirst(prefix.count)
        }
    }

    private func send() {
        do {
            let comment = try appState.addComment(postID: postID, replyingTo: replyTarget?.id, body: draft)
            draft = ""
            replyTarget = nil
            reveal(comment.id)
            // The new row needs one layout pass before the scroll view can find it.
            DispatchQueue.main.async { scrollTarget = comment.id }
        } catch LocalStoreError.commentNotFound {
            replyTarget = nil
            errorMessage = "That comment was deleted. Send again to post yours on its own."
        } catch {
            errorMessage = "Your comment did not post. Try again."
        }
    }
}
