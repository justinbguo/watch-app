import SwiftUI

enum NotificationPromptCopy {
    static let title = "Get a reminder before you’re billed"
    static let enable = "Remind me"
    static let notNow = "Not now"
    static let deniedTitle = "Notifications are off"
    static let openSettings = "Open Settings"

    static func subtitle(remindOn: String, billedOn: String) -> String {
        "One notification on \(remindOn). Your trial ends \(billedOn)."
    }

    static func deniedSubtitle(billedOn: String) -> String {
        "Turn them on in Settings to get the reminder. Your trial ends \(billedOn) either way."
    }
}

/// Asked only after a trial starts, when a reminder is worth something.
struct NotificationPromptView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.openURL) private var openURL
    @State private var isDenied = false
    @State private var isAsking = false

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            Text(isDenied ? NotificationPromptCopy.deniedTitle : NotificationPromptCopy.title)
                .font(AppTheme.Typography.title)
                .tracking(AppTheme.Tracking.title)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("notification-title")

            Text(subtitle)
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if isDenied {
                PrimaryButton(title: NotificationPromptCopy.openSettings, accessibilityID: "notification-settings") {
                    appState.dismissNotificationPrompt()
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            } else {
                PrimaryButton(
                    title: NotificationPromptCopy.enable,
                    accessibilityID: "notification-enable",
                    isLoading: isAsking,
                    loadingTitle: "Enabling reminder…",
                    action: ask
                )
            }

            SecondaryButton(title: NotificationPromptCopy.notNow, accessibilityID: "notification-not-now") {
                appState.dismissNotificationPrompt()
            }
        }
        .padding(.top, AppTheme.Space.xs)
    }

    private var subtitle: String {
        let endsAt = appState.entitlementState.trialEndsAt ?? Date()
        let billedOn = TrialReminder.shortDate(endsAt)
        if isDenied { return NotificationPromptCopy.deniedSubtitle(billedOn: billedOn) }
        let remindOn = TrialReminder.shortDate(TrialReminder.fireDate(trialEndsAt: endsAt) ?? endsAt)
        return NotificationPromptCopy.subtitle(remindOn: remindOn, billedOn: billedOn)
    }

    private func ask() {
        isAsking = true
        Task {
            let isAllowed = await TrialReminder.requestPermission()
            isAsking = false
            if isAllowed {
                appState.requestNotifications()
            } else {
                appState.track("notification_prompt", properties: ["action": "denied"])
                isDenied = true
            }
        }
    }
}
