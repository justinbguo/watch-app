import SwiftUI
import UserNotifications

enum NotificationPromptCopy {
    static let title = "A quiet note when values move"
    static let subtitle = "TimeBox can ping you when a watch in your collection moves."
    static let enable = "Enable reminders"
    static let notNow = "Not now"
    static let previewTitle = "Submariner 124060"
    static let previewDelta = "+$320 this month"
}

struct NotificationPromptView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            notificationPreview

            Text(NotificationPromptCopy.title)
                .font(AppTheme.Typography.title)
                .tracking(AppTheme.Tracking.title)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("notification-title")

            Text(NotificationPromptCopy.subtitle)
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            PrimaryButton(title: NotificationPromptCopy.enable, accessibilityID: "notification-enable") {
                requestPermission()
            }

            SecondaryButton(title: NotificationPromptCopy.notNow, accessibilityID: "notification-not-now") {
                appState.dismissNotificationPrompt()
            }
        }
        .padding(.top, AppTheme.Space.xs)
    }

    private var notificationPreview: some View {
        HStack(spacing: AppTheme.Space.sm) {
            WatchArtworkView(
                sample: SampleWatchCatalog.rolexSubmariner,
                size: 52,
                presentation: .plain
            )
            VStack(alignment: .leading, spacing: 2) {
                Text("TimeBox")
                    .font(AppTheme.Typography.captionEmphasis)
                    .tracking(AppTheme.Tracking.tight)
                    .foregroundStyle(AppTheme.Color.accent)
                Text(NotificationPromptCopy.previewTitle)
                    .font(AppTheme.Typography.headline)
                    .tracking(AppTheme.Tracking.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
                Text(NotificationPromptCopy.previewDelta)
                    .font(AppTheme.Typography.mono(size: 13, weight: .medium))
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.positive)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(AppTheme.Space.sm)
        .background(AppTheme.Color.surfaceSecondary)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
        .accessibilityHidden(true)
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
