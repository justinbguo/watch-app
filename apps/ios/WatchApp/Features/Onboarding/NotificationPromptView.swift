import SwiftUI
import UserNotifications

struct NotificationPromptView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.lg) {
            Text("A quiet note when values move")
                .font(Tokens.Typography.title)
                .tracking(Tokens.Tracking.title)
                .foregroundStyle(Tokens.Color.textPrimary)
                .accessibilityIdentifier("notification-title")
            Text("We ask only after your first watch is saved. You can change this later in Settings.")
                .font(Tokens.Typography.body)
                .foregroundStyle(Tokens.Color.textSecondary)
            Spacer()
            PrimaryButton(title: "Enable reminders", accessibilityID: "notification-enable") {
                requestPermission()
            }
            SecondaryButton(title: "Not now", accessibilityID: "notification-not-now") {
                appState.dismissNotificationPrompt()
            }
        }
        .padding(Tokens.Space.lg)
        .frame(minHeight: 280)
        .watchScreenBackground()
    }

    private func requestPermission() {
        if LaunchConfiguration.isUITestMode {
            appState.requestNotifications()
            return
        }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { _, _ in
            DispatchQueue.main.async {
                appState.requestNotifications()
            }
        }
    }
}
