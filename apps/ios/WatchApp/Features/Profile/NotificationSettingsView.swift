import SwiftUI

struct NotificationSettingsView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        ScrollView {
            GroupedSection(title: "Reminders") {
                Toggle(isOn: reminderBinding) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Daily wear reminder")
                            .font(AppTheme.Typography.body)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                        Text("A quiet nudge to log the watch you wore.")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                    }
                }
                .tint(AppTheme.Color.accent)
                .padding(.horizontal, AppTheme.Space.md)
                .padding(.vertical, AppTheme.Space.sm)
                .accessibilityIdentifier("profile-notifications-toggle")
            }
            .padding(.top, AppTheme.Space.md)
        }
        .watchScreenBackground()
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var reminderBinding: Binding<Bool> {
        Binding(
            get: { appState.dailyWearReminderEnabled },
            set: { appState.setDailyWearReminder($0) }
        )
    }
}

struct AppearanceSettingsView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        ScrollView {
            GroupedSection(title: "Appearance") {
                ForEach(Array(AppearancePreference.allCases.enumerated()), id: \.element) { index, option in
                    Button {
                        Haptics.selection()
                        appState.setAppearance(option)
                    } label: {
                        GroupedRow(
                            title: option.displayName,
                            showsDivider: index < AppearancePreference.allCases.count - 1
                        ) {
                            if appState.preferences.appearance == option {
                                Image(systemName: "checkmark")
                                    .font(AppTheme.Typography.captionEmphasis)
                                    .foregroundStyle(AppTheme.Color.accent)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("profile-appearance-\(option.rawValue)")
                }
            }
            .padding(.top, AppTheme.Space.md)
        }
        .watchScreenBackground()
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CurrencySettingsView: View {
    var body: some View {
        ScrollView {
            GroupedSection(title: "Currency") {
                GroupedRow(title: "USD", subtitle: "Watch App currently prices collections in US dollars.", showsDivider: false) {
                    Image(systemName: "checkmark")
                        .font(AppTheme.Typography.captionEmphasis)
                        .foregroundStyle(AppTheme.Color.accent)
                }
            }
            .padding(.top, AppTheme.Space.md)
        }
        .watchScreenBackground()
        .navigationTitle("Currency")
        .navigationBarTitleDisplayMode(.inline)
    }
}
