import SwiftUI

struct TesterControls: View {
    @EnvironmentObject private var appState: AppState
    @State private var activityMessage: String?
    @State private var followerMessage: String?

    var body: some View {
        GroupedSection(title: "Tester controls") {
            VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                #if DEBUG
                caption("Build: \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?") (\(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"))")
                    .accessibilityIdentifier("tester-build")
                caption("Server: \(SupabaseConfiguration.current()?.serverName ?? "none")")
                    .accessibilityIdentifier("tester-server")
                #endif
                caption("Feed lock")
                HStack(spacing: AppTheme.Space.xs) {
                    chip("0/3 Locked", id: "tester-feed-0") { appState.setTesterFeedProgress(0) }
                    chip("2/3 Almost", id: "tester-feed-2") { appState.setTesterFeedProgress(2) }
                    chip("3/3 Unlocked", id: "tester-feed-3") { appState.setTesterFeedProgress(3) }
                }

                caption("Subscription tier")
                HStack(spacing: AppTheme.Space.xs) {
                    chip("Free", id: "tester-tier-free") { appState.setTesterPlan(.free) }
                    chip("Monthly", id: "tester-tier-monthly") { appState.setTesterPlan(.standardMonthly) }
                    chip("Annual", id: "tester-tier-annual") { appState.setTesterPlan(.standardAnnual) }
                }
                HStack(spacing: AppTheme.Space.xs) {
                    chip("Annual 50%", id: "tester-tier-annual-rescue") {
                        appState.setTesterPlan(.standardAnnual, offer: .rescue)
                    }
                    chip("Lifetime", id: "tester-tier-lifetime") { appState.setTesterPlan(.lifetime) }
                }

                SecondaryButton(title: "Simulate likes and comments", accessibilityID: "tester-feed-activity") {
                    let count = appState.simulateFeedActivity()
                    activityMessage = count == 0
                        ? "Every collector is blocked."
                        : "Added \(count). Open the bell in Feed."
                }
                if let activityMessage {
                    caption(activityMessage)
                        .accessibilityIdentifier("tester-feed-activity-result")
                }
                SecondaryButton(title: "Add a follower", accessibilityID: "tester-add-follower") {
                    followerMessage = appState.simulateNewFollower()
                        .map { "\($0.resolvedDisplayName) follows you now." }
                        ?? "Every collector follows you or is blocked."
                }
                if let followerMessage {
                    caption(followerMessage)
                        .accessibilityIdentifier("tester-add-follower-result")
                }
                SecondaryButton(title: "Load Demo Collection", accessibilityID: "tester-load-demo") {
                    appState.loadDemoCollectionFromProfile()
                }
                SecondaryButton(title: "Reset to Onboarding", accessibilityID: "tester-reset-onboarding") {
                    appState.resetToOnboarding()
                }
            }
            .padding(AppTheme.Space.md)
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(AppTheme.Typography.caption)
            .foregroundStyle(AppTheme.Color.textSecondary)
    }

    private func chip(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        CompactGhostButton(title: title, fillsWidth: true, accessibilityID: id, action: action)
    }
}
