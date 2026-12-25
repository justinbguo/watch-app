import SwiftUI

struct BlockedUsersView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        SettingsPage(title: "Blocked Users", stageID: "blocked-users") {
            if appState.blockedUsers.isEmpty {
                EmptyState(
                    title: "No blocked collectors",
                    message: "Blocked accounts disappear from your feed. You can unblock them here."
                )
            } else {
                GroupedSection(title: nil) {
                    ForEach(appState.blockedUsers) { user in
                        HStack(spacing: AppTheme.Space.sm) {
                            CollectorRowLabel(name: user.displayName, handle: user.handle)
                            CompactGhostButton(title: "Unblock", accessibilityID: "blocked-unblock-\(user.handle)") {
                                try? appState.unblockUser(blockedID: user.blockedID)
                            }
                        }
                        .padding(.horizontal, AppTheme.Space.md)
                        .padding(.vertical, AppTheme.Space.xxs)
                    }
                }
            }
        }
    }
}
