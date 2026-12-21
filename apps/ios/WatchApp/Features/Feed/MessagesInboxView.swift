import SwiftUI

struct MessagesInboxView: View {
    @EnvironmentObject private var appState: AppState
    @State private var query = ""

    var onOpenThread: (UUID) -> Void

    var body: some View {
        VStack(spacing: 0) {
            searchField
                .padding(.horizontal, AppTheme.Space.md)
                .padding(.top, AppTheme.Space.xs)
                .padding(.bottom, AppTheme.Space.sm)

            if filteredThreads.isEmpty {
                EmptyState(
                    title: query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? "No messages yet"
                        : "No matching conversations",
                    message: query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? "Message a collector from a wrist shot to start a thread."
                        : "Try a collector name, handle, or watch."
                )
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(filteredThreads.enumerated()), id: \.element.id) { index, thread in
                            Button {
                                Haptics.lightImpact()
                                onOpenThread(thread.id)
                            } label: {
                                MessageThreadRow(
                                    thread: thread,
                                    showsDivider: index < filteredThreads.count - 1
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.bottom, AppTheme.Space.md)
                }
            }
        }
        .watchScreenBackground()
        .watchHidesTabBar()
        .navigationTitle("Messages")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .onAppear {
            appState.track("messages_inbox_opened")
        }
        .accessibilityIdentifier("messages-inbox")
    }

    private var searchField: some View {
        HStack(spacing: AppTheme.Space.xs) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppTheme.Color.textTertiary)
            TextField("Search collectors or watches", text: $query)
                .font(AppTheme.Typography.callout)
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
                .accessibilityIdentifier("messages-search")
        }
        .padding(.horizontal, AppTheme.Space.sm)
        .frame(minHeight: AppTheme.TapTarget.minimum)
        .background(AppTheme.Color.surfaceSecondary)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
    }

    private var filteredThreads: [MessageThread] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return appState.messageThreads }
        return appState.messageThreads.filter { thread in
            thread.collector.resolvedDisplayName.localizedCaseInsensitiveContains(trimmed)
                || thread.collector.resolvedHandle.localizedCaseInsensitiveContains(trimmed)
                || thread.lastMessagePreview.localizedCaseInsensitiveContains(trimmed)
                || (thread.watchContext?.displayTitle.localizedCaseInsensitiveContains(trimmed) ?? false)
                || (thread.watchContext?.reference.localizedCaseInsensitiveContains(trimmed) ?? false)
        }
    }
}

struct MessageThreadRow: View {
    let thread: MessageThread
    var showsDivider: Bool = true

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: AppTheme.Space.sm) {
                CollectorAvatar(name: thread.collector.resolvedDisplayName)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.xs) {
                        Text(thread.collector.resolvedDisplayName)
                            .font(AppTheme.Typography.headline)
                            .tracking(AppTheme.Tracking.headline)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .lineLimit(1)
                        Spacer(minLength: AppTheme.Space.xs)
                        Text(Self.relativeTime(thread.lastMessageAt))
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textTertiary)
                    }

                    if let context = thread.watchContext {
                        WatchContextPill(context: context)
                    }

                    HStack(alignment: .center, spacing: AppTheme.Space.xs) {
                        Text(thread.lastMessagePreview.isEmpty ? "No messages yet" : thread.lastMessagePreview)
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(thread.hasUnread ? AppTheme.Color.textPrimary : AppTheme.Color.textSecondary)
                            .lineLimit(1)
                        Spacer(minLength: AppTheme.Space.xs)
                        if thread.hasUnread {
                            UnreadBadgeDot()
                        }
                    }
                }
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Layout.watchRowVerticalPadding)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(rowAccessibilityLabel)
            .accessibilityIdentifier("message-thread-\(thread.collector.resolvedHandle)")

            if showsDivider {
                HairlineDivider()
                    .padding(.leading, AppTheme.Space.md + AppTheme.Layout.messageAvatar + AppTheme.Space.sm)
            }
        }
    }

    private var rowAccessibilityLabel: String {
        var parts = [thread.collector.resolvedDisplayName]
        if let context = thread.watchContext {
            parts.append(context.displayTitle)
        }
        if !thread.lastMessagePreview.isEmpty {
            parts.append(thread.lastMessagePreview)
        }
        if thread.hasUnread {
            parts.append("Unread")
        }
        return parts.joined(separator: ", ")
    }

    private static func relativeTime(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
