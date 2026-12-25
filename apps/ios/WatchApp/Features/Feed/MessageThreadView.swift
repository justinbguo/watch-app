import SwiftUI

struct MessageThreadView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var router: SocialRouter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let threadID: UUID

    @State private var draft = ""
    @State private var reactingMessageID: UUID?

    var body: some View {
        VStack(spacing: 0) {
            if let thread {
                threadBody(thread)
            } else {
                EmptyState(
                    title: "Conversation unavailable",
                    message: "This thread is no longer in your inbox."
                )
            }
        }
        .watchScreenBackground()
        .watchHidesTabBar()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                if let thread {
                    Button {
                        Haptics.lightImpact()
                        router.open(.collector(thread.collector.id))
                    } label: {
                        HStack(spacing: AppTheme.Space.xs) {
                            CollectorAvatar(name: thread.collector.resolvedDisplayName, collectorID: thread.collector.id, size: 32)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(thread.collector.resolvedDisplayName)
                                    .font(AppTheme.Typography.headline)
                                    .tracking(AppTheme.Tracking.headline)
                                    .foregroundStyle(AppTheme.Color.textPrimary)
                                    .lineLimit(1)
                                Text(thread.collector.resolvedHandle)
                                    .font(AppTheme.Typography.caption)
                                    .foregroundStyle(AppTheme.Color.textSecondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .buttonStyle(QuietButtonStyle())
                    .accessibilityHint("Opens their profile")
                    .accessibilityIdentifier("message-thread-header")
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            MessageComposerBar(text: $draft, onSend: send)
        }
        .onAppear {
            appState.markThreadRead(threadID)
            appState.track(
                "message_thread_opened",
                properties: ["thread_id": threadID.uuidString]
            )
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "message-thread")
        }
    }

    private var thread: MessageThread? {
        appState.thread(id: threadID)
    }

    private var messages: [DirectMessage] {
        appState.messages(in: threadID)
    }

    @ViewBuilder
    private func threadBody(_ thread: MessageThread) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: AppTheme.Layout.messageTurnSpacing) {
                    if messages.isEmpty {
                        conversationStarters
                    }

                    ForEach(messages) { message in
                        MessageBubble(
                            message: message,
                            isOutgoing: message.isOutgoing(currentUserID: appState.messagingUserID),
                            collectorName: thread.collector.resolvedDisplayName,
                            showsReactions: reactingMessageID == message.id,
                            onToggleReactions: {
                                withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion)) {
                                    reactingMessageID = reactingMessageID == message.id ? nil : message.id
                                }
                            },
                            onReact: { emoji in
                                try? appState.toggleReaction(threadID: threadID, messageID: message.id, emoji: emoji)
                                reactingMessageID = nil
                            }
                        )
                        .id(message.id)
                        .transition(
                            reduceMotion
                                ? .opacity
                                : .asymmetric(
                                    insertion: .opacity.combined(with: .scale(scale: 0.96)).combined(with: .move(edge: .bottom)),
                                    removal: .opacity
                                )
                        )
                    }
                }
                .padding(.horizontal, AppTheme.Space.md)
                .padding(.vertical, AppTheme.Space.xs)
                .animation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion), value: messages.count)
            }
            .scrollIndicators(.hidden)
            .onAppear {
                scrollToBottom(proxy)
            }
            .onChange(of: messages.count) { _, _ in
                scrollToBottom(proxy)
            }
        }
    }

    private var conversationStarters: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            Text("Say hello")
                .font(AppTheme.Typography.headline)
                .tracking(AppTheme.Tracking.headline)
                .foregroundStyle(AppTheme.Color.textPrimary)
            ForEach(MessageConversation.starters, id: \.self) { starter in
                Button {
                    Haptics.selection()
                    draft = starter
                } label: {
                    Text(starter)
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, AppTheme.Space.sm)
                        .padding(.vertical, AppTheme.Space.sm)
                        .watchInputField(cornerRadius: AppTheme.Radius.lg)
                }
                .buttonStyle(TactileButtonStyle())
                .accessibilityIdentifier("message-starter-\(starter)")
            }
        }
        .padding(.bottom, AppTheme.Space.sm)
        .accessibilityIdentifier("message-conversation-starters")
    }

    private func send() {
        let body = draft
        do {
            _ = try appState.sendMessage(threadID: threadID, body: body)
            draft = ""
            Haptics.lightImpact()
        } catch {
            return
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        guard let last = messages.last else { return }
        DispatchQueue.main.async {
            withAnimation(AppTheme.Motion.snappy) {
                proxy.scrollTo(last.id, anchor: .bottom)
            }
        }
    }
}

struct MessageBubble: View {
    let message: DirectMessage
    let isOutgoing: Bool
    var collectorName: String = "Collector"
    var showsReactions: Bool = false
    var onToggleReactions: () -> Void = {}
    var onReact: (String) -> Void = { _ in }

    var body: some View {
        HStack(alignment: .bottom, spacing: AppTheme.Space.xs) {
            if isOutgoing {
                Spacer(minLength: AppTheme.Layout.messageBubbleGutter)
            } else {
                CollectorAvatar(name: collectorName, size: 28)
            }
            VStack(alignment: isOutgoing ? .trailing : .leading, spacing: AppTheme.Layout.messageTimestampSpacing) {
                Text(message.body)
                    .font(AppTheme.Typography.body)
                    .foregroundStyle(isOutgoing ? AppTheme.Color.buttonLabel : AppTheme.Color.textPrimary)
                    .padding(.horizontal, AppTheme.Space.sm)
                    .padding(.vertical, 8)
                    .background(bubbleFill)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: Color.black.opacity(0.08), radius: 8, y: 2)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onToggleReactions)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier(isOutgoing ? "message-bubble-outgoing" : "message-bubble-incoming")

                if showsReactions {
                    HStack(spacing: AppTheme.Space.xs) {
                        ForEach(MessageConversation.reactionChoices, id: \.self) { emoji in
                            Button {
                                Haptics.lightImpact()
                                onReact(emoji)
                            } label: {
                                Text(emoji)
                                    .font(AppTheme.Typography.callout)
                                    .frame(width: 36, height: 36)
                                    .background(AppTheme.Color.surface)
                                    .clipShape(Circle())
                                    .shadow(color: Color.black.opacity(0.08), radius: 4, y: 1)
                            }
                            .buttonStyle(TactileButtonStyle())
                            .accessibilityIdentifier("message-react-\(emoji)")
                        }
                    }
                }

                if !message.reactions.isEmpty {
                    Text(reactionSummary)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .accessibilityIdentifier("message-reaction-summary")
                }

                Text(Self.timestamp(message.createdAt))
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textTertiary)
            }
            if !isOutgoing {
                Spacer(minLength: AppTheme.Layout.messageBubbleGutter)
            }
        }
        .frame(maxWidth: .infinity, alignment: isOutgoing ? .trailing : .leading)
        .accessibilityElement(children: .contain)
    }

    private var bubbleFill: Color {
        isOutgoing ? AppTheme.Color.buttonFill : AppTheme.Color.surface
    }

    private var reactionSummary: String {
        let grouped = Dictionary(grouping: message.reactions.values, by: { $0 })
        return grouped.keys.sorted().map { emoji in
            let count = grouped[emoji]?.count ?? 0
            return count > 1 ? "\(emoji) \(count)" : emoji
        }
        .joined(separator: "  ")
    }

    private static func timestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: date)
    }
}
