import SwiftUI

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
        .scrollIndicators(.hidden)
        .watchScreenBackground()
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CurrencySettingsView: View {
    var body: some View {
        ScrollView {
            GroupedSection(title: "Currency") {
                GroupedRow(title: "USD", subtitle: "TimeBox currently prices collections in US dollars.", showsDivider: false) {
                    Image(systemName: "checkmark")
                        .font(AppTheme.Typography.captionEmphasis)
                        .foregroundStyle(AppTheme.Color.accent)
                }
            }
            .padding(.top, AppTheme.Space.md)
        }
        .scrollIndicators(.hidden)
        .watchScreenBackground()
        .navigationTitle("Currency")
        .navigationBarTitleDisplayMode(.inline)
    }
}
