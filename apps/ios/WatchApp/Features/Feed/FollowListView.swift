import SwiftUI

struct FollowListView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var router: SocialRouter
    let collectorID: UUID

    @State private var kind: FollowListKind

    init(collectorID: UUID, kind: FollowListKind) {
        self.collectorID = collectorID
        _kind = State(initialValue: kind)
    }

    private var isMe: Bool { collectorID == appState.profile.id }

    var body: some View {
        let collectors = appState.followList(kind, of: collectorID)
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                EditorialRailRow(
                    options: FollowListKind.allCases,
                    selection: $kind,
                    title: \.rawValue,
                    accessibilityID: { "follow-tab-\($0.rawValue.lowercased())" }
                )
                if collectors.isEmpty {
                    ProfileNote(emptyMessage)
                        .accessibilityIdentifier("follow-list-empty")
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(collectors) { row($0) }
                    }
                }
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.xs)
            .padding(.bottom, AppTheme.Space.xl)
        }
        .scrollIndicators(.hidden)
        .watchScreenBackground()
        .watchHidesTabBar()
        .navigationTitle(appState.collectorProfile(id: collectorID)?.collector.resolvedDisplayName ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .onAppear {
            appState.track(
                "follow_list_opened",
                properties: ["kind": kind.rawValue.lowercased(), "is_me": isMe ? "true" : "false"]
            )
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "follow-list")
        }
    }

    private func row(_ collector: MessageCollector) -> some View {
        HStack(spacing: AppTheme.Space.sm) {
            Button {
                Haptics.lightImpact()
                router.open(.collector(collector.id))
            } label: {
                CollectorRowLabel(name: collector.resolvedDisplayName, handle: collector.resolvedHandle, collectorID: collector.id)
            }
            .buttonStyle(QuietButtonStyle())
            .accessibilityIdentifier("follow-row-\(collector.resolvedHandle)")

            if collector.id != appState.profile.id {
                FollowButton(collector: collector, size: .compact)
            }
        }
    }

    private var emptyMessage: String {
        switch (kind, isMe) {
        case (.followers, true): "Collectors who follow you show up here."
        case (.followers, false): "No followers yet."
        case (.following, true): "Open a collector from the Feed and tap Follow."
        case (.following, false): "Not following anyone yet."
        }
    }
}

/// Avatar, name, and handle in a list of collectors.
struct CollectorRowLabel: View {
    let name: String
    let handle: String
    var collectorID: UUID?

    var body: some View {
        HStack(spacing: AppTheme.Space.sm) {
            CollectorAvatar(name: name, collectorID: collectorID, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(AppTheme.Typography.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                Text(handle)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.vertical, AppTheme.Space.xs)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
