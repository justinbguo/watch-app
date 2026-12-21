import SwiftUI

struct MessageThreadView: View {
    @EnvironmentObject private var appState: AppState
    let threadID: UUID

    @State private var draft = ""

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
                    HStack(spacing: AppTheme.Space.xs) {
                        CollectorAvatar(name: thread.collector.resolvedDisplayName, size: 32)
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
                    .accessibilityElement(children: .combine)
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
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("message-thread")
    }

    private var thread: MessageThread? {
        appState.thread(id: threadID)
    }

    private var messages: [DirectMessage] {
        appState.messages(in: threadID)
    }

    @ViewBuilder
    private func threadBody(_ thread: MessageThread) -> some View {
        VStack(spacing: 0) {
            if let context = thread.watchContext {
                WatchContextCard(context: context)
                    .padding(.horizontal, AppTheme.Space.md)
                    .padding(.top, AppTheme.Space.sm)
                    .padding(.bottom, AppTheme.Space.xs)
            }

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                        ForEach(messages) { message in
                            MessageBubble(
                                message: message,
                                isOutgoing: message.isOutgoing(currentUserID: appState.messagingUserID)
                            )
                            .id(message.id)
                        }
                    }
                    .padding(.horizontal, AppTheme.Space.md)
                    .padding(.vertical, AppTheme.Space.sm)
                }
                .onAppear {
                    scrollToBottom(proxy)
                }
                .onChange(of: messages.count) { _, _ in
                    scrollToBottom(proxy)
                }
            }
        }
    }

    private func send() {
        let body = draft
        do {
            _ = try appState.sendMessage(threadID: threadID, body: body)
            draft = ""
        } catch {
            return
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        guard let last = messages.last else { return }
        DispatchQueue.main.async {
            withAnimation(AppTheme.Motion.quick) {
                proxy.scrollTo(last.id, anchor: .bottom)
            }
        }
    }
}

struct MessageBubble: View {
    let message: DirectMessage
    let isOutgoing: Bool

    var body: some View {
        HStack {
            if isOutgoing { Spacer(minLength: 48) }
            VStack(alignment: isOutgoing ? .trailing : .leading, spacing: 4) {
                Text(message.body)
                    .font(AppTheme.Typography.body)
                    .foregroundStyle(isOutgoing ? AppTheme.Color.buttonLabel : AppTheme.Color.textPrimary)
                    .padding(.horizontal, AppTheme.Space.sm)
                    .padding(.vertical, 10)
                    .background(isOutgoing ? AppTheme.Color.buttonFill : AppTheme.Color.surfaceSecondary)
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
                Text(Self.timestamp(message.createdAt))
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textTertiary)
            }
            if !isOutgoing { Spacer(minLength: 48) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(isOutgoing ? "message-bubble-outgoing" : "message-bubble-incoming")
    }

    private static func timestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: date)
    }
}
