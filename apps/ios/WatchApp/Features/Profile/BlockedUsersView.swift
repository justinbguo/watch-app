import SwiftUI

struct BlockedUsersView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Group {
            if appState.blockedUsers.isEmpty {
                EmptyState(
                    title: "No blocked collectors",
                    message: "Blocked accounts disappear from your feed. You can unblock them here.",
                    actionTitle: nil,
                    action: nil
                )
            } else {
                List {
                    ForEach(appState.blockedUsers) { user in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(user.displayName)
                                    .font(Tokens.Typography.headline)
                                Text(user.handle)
                                    .font(Tokens.Typography.caption)
                                    .foregroundStyle(Tokens.Color.textSecondary)
                            }
                            Spacer()
                            Button("Unblock") {
                                try? appState.unblockUser(blockedID: user.blockedID)
                            }
                            .accessibilityIdentifier("blocked-unblock-\(user.handle)")
                        }
                        .padding(.vertical, Tokens.Space.xs)
                    }
                }
                .scrollIndicators(.hidden)
                .scrollContentBackground(.hidden)
            }
        }
        .watchScreenBackground()
        .watchTabBarClearance()
        .navigationTitle("Blocked Users")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}
