import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var router: SocialRouter
    @State private var showDeleteStepOne = false
    @State private var showDeleteStepTwo = false
    @State private var restoreMessage: String?
    @State private var showFontLicenses = false

    var body: some View {
        SettingsPage(title: "Settings", stageID: "settings") {
            planSection
            accountSection
            signInSection
            preferencesSection
            deleteSection
            TesterControls()
        }
        .onAppear { appState.track("settings_opened") }
        .customPopup(
            isPresented: $showFontLicenses,
            style: .card,
            accessibilityID: "font-licenses-popup",
            closeAccessibilityID: "font-licenses-close"
        ) {
            FontLicensesCard()
        }
        .alert("Delete account?", isPresented: $showDeleteStepOne) {
            Button("Continue", role: .destructive) {
                showDeleteStepTwo = true
            }
            .accessibilityIdentifier("profile-delete-continue")
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes your collection, feed, invites, and profile from this device.")
        }
        .alert("Delete everything?", isPresented: $showDeleteStepTwo) {
            Button("Delete Account", role: .destructive) {
                router.path = []
                appState.deleteAccount()
            }
            .accessibilityIdentifier("profile-delete-confirm")
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This cannot be undone. TimeBox returns to the opening screen.")
        }
    }

    private var planSection: some View {
        GroupedSection(title: "Plan") {
            HStack(spacing: AppTheme.Space.sm) {
                Text(planLabel)
                    .font(AppTheme.Typography.headline)
                    .tracking(AppTheme.Tracking.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .accessibilityIdentifier("profile-membership-copy")
                Spacer(minLength: AppTheme.Space.sm)
                if appState.entitlementState.plan != .lifetime {
                    CompactHeaderPillButton(
                        title: "Upgrade",
                        systemImage: "crown.fill",
                        accessibilityID: "profile-upgrade",
                        accessibilityLabel: "Upgrade"
                    ) {
                        appState.presentPaywall(.settingsUpgrade)
                    }
                }
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.xs)
            HairlineDivider()
                .padding(.leading, AppTheme.Space.md)
            SettingsRow(
                title: "Restore Purchases",
                subtitle: restoreMessage,
                systemImage: "arrow.clockwise",
                showsDivider: false,
                showsChevron: false,
                accessibilityID: "profile-restore"
            ) {
                Task {
                    let restored = await appState.restorePurchasesFromStore()
                    restoreMessage = restored
                        ? "Purchases restored for this device."
                        : (appState.lastPurchaseError ?? "No purchases to restore.")
                }
            }
        }
    }

    private var accountSection: some View {
        GroupedSection(title: "Account") {
            SettingsRow(
                title: "View public profile",
                systemImage: "person.crop.circle",
                accessibilityID: "profile-public"
            ) {
                router.open(.collector(appState.profile.id))
            }
            GroupedRow(title: "Friends invited", systemImage: "person.2") {
                SettingsValue(text: appState.userProfile.friendsInvitedLabel, isNumeric: true)
                    .accessibilityIdentifier("profile-stat-friends")
            }
            SettingsRow(
                title: "Blocked Users",
                systemImage: "hand.raised",
                value: SettingsValue(text: "\(appState.blockedUsers.count)", isNumeric: true),
                showsDivider: false,
                accessibilityID: "profile-blocked-users"
            ) {
                router.open(.blockedUsers)
            }
        }
    }

    private var signInSection: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            GroupedSection(title: "Sign in") {
                SettingsRow(
                    title: appState.preferences.signedInWithApple ? "Signed in with Apple" : "Continue with Apple",
                    systemImage: "apple.logo",
                    isChecked: appState.preferences.signedInWithApple,
                    showsChevron: false,
                    accessibilityID: "profile-continue-apple",
                    action: appState.toggleAppleSignIn
                )
                SettingsRow(
                    title: appState.preferences.signedInWithGoogle ? "Signed in with Google" : "Continue with Google",
                    leadingAccessory: AnyView(GoogleGMark(size: 18)),
                    isChecked: appState.preferences.signedInWithGoogle,
                    showsDivider: false,
                    showsChevron: false,
                    accessibilityID: "profile-continue-google",
                    action: appState.toggleGoogleSignIn
                )
            }
            Text("By continuing you agree to the Terms and Privacy Policy.")
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .padding(.horizontal, AppTheme.Space.md)
        }
    }

    private var preferencesSection: some View {
        GroupedSection(title: "Preferences") {
            SettingsRow(
                title: "Appearance",
                systemImage: "circle.lefthalf.filled",
                value: SettingsValue(text: appState.preferences.appearance.displayName),
                accessibilityID: "profile-appearance"
            ) {
                router.open(.appearance)
            }
            Toggle(isOn: hapticsBinding) {
                HStack(spacing: AppTheme.Space.sm) {
                    Image(systemName: "waveform")
                        .font(.system(size: 16, weight: .semibold))
                        .frame(width: 28, height: 28)
                        .accessibilityHidden(true)
                    Text("Haptics")
                        .font(AppTheme.Typography.body)
                }
                .foregroundStyle(AppTheme.Color.textPrimary)
            }
            .tint(AppTheme.Color.accent)
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.sm)
            .accessibilityIdentifier("profile-haptics")
            HairlineDivider()
                .padding(.leading, 52)
            GroupedRow(
                title: "Currency",
                subtitle: "TimeBox prices collections in US dollars.",
                systemImage: "dollarsign.circle",
                showsDivider: true
            ) {
                SettingsValue(text: appState.preferences.currencyCode, isNumeric: true)
            }
            SettingsRow(
                title: "Font licenses",
                systemImage: "textformat",
                showsDivider: false,
                accessibilityID: "profile-font-licenses"
            ) {
                showFontLicenses = true
            }
        }
    }

    private var deleteSection: some View {
        GroupedSection(title: nil) {
            SettingsRow(
                title: "Delete Account",
                systemImage: "trash",
                titleColor: AppTheme.Color.negative,
                showsDivider: false,
                showsChevron: false,
                accessibilityID: "profile-delete-account"
            ) {
                showDeleteStepOne = true
            }
        }
    }

    private var hapticsBinding: Binding<Bool> {
        Binding(
            get: { appState.preferences.hapticsEnabled },
            set: { appState.setHapticsEnabled($0) }
        )
    }

    private var planLabel: String {
        let label = appState.entitlementState.plan.profilePlanLabel
        return appState.entitlementState.isRescueOffer ? "\(label) rescue" : label
    }
}

/// Bundled OFL notices for Inter, JetBrains Mono, and Instrument Serif.
struct FontLicensesCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            Text("Font licenses")
                .font(AppTheme.Typography.title3)
                .tracking(AppTheme.Tracking.title)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("font-licenses-title")
            ScrollView {
                Text(FontLicenseCopy.combinedNotice)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("font-licenses-body")
            }
            .scrollIndicators(.hidden)
            .frame(maxHeight: 360)
        }
    }
}

enum FontLicenseCopy {
    static var combinedNotice: String {
        [
            notice(named: "Inter-OFL", fallback: "Inter is licensed under the SIL Open Font License, Version 1.1."),
            notice(named: "OFL", fallback: "JetBrains Mono is licensed under the SIL Open Font License, Version 1.1."),
            notice(named: "InstrumentSerif-OFL", fallback: "Instrument Serif is licensed under the SIL Open Font License, Version 1.1.")
        ].joined(separator: "\n\n")
    }

    private static func notice(named resource: String, fallback: String) -> String {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8),
              !text.isEmpty else {
            return fallback
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct AppearanceSettingsView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        SettingsPage(title: "Appearance", stageID: "settings-appearance") {
            GroupedSection(title: nil) {
                ForEach(AppearancePreference.allCases, id: \.self) { option in
                    SettingsRow(
                        title: option.displayName,
                        isChecked: appState.preferences.appearance == option,
                        showsDivider: option != AppearancePreference.allCases.last,
                        showsChevron: false,
                        accessibilityID: "profile-appearance-\(option.rawValue)"
                    ) {
                        appState.setAppearance(option)
                    }
                }
            }
        }
    }
}

/// Scroll page with a small title, shared by Settings and the pages under it.
struct SettingsPage<Content: View>: View {
    let title: String
    var stageID: String
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                content
            }
            .padding(.top, AppTheme.Space.sm)
            .padding(.bottom, AppTheme.Space.xl)
        }
        .scrollIndicators(.hidden)
        .watchScreenBackground()
        .watchHidesTabBar()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: stageID)
        }
    }
}

struct SettingsValue: View {
    let text: String
    var isNumeric = false

    var body: some View {
        Text(text)
            .font(isNumeric ? AppTheme.Typography.mono(size: 15, weight: .medium) : AppTheme.Typography.callout)
            .monospacedDigit()
            .foregroundStyle(AppTheme.Color.textSecondary)
    }
}

/// One tappable settings row. A chevron means the row opens a page.
struct SettingsRow: View {
    let title: String
    var subtitle: String?
    var systemImage: String?
    var leadingAccessory: AnyView?
    var titleColor: Color = AppTheme.Color.textPrimary
    var value: SettingsValue?
    var isChecked = false
    var showsDivider = true
    var showsChevron = true
    var accessibilityID: String
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.lightImpact()
            action()
        } label: {
            GroupedRow(
                title: title,
                subtitle: subtitle,
                systemImage: systemImage,
                leadingAccessory: leadingAccessory,
                titleColor: titleColor,
                showsDivider: showsDivider
            ) {
                HStack(spacing: AppTheme.Space.xs) {
                    value
                    if isChecked {
                        Image(systemName: "checkmark")
                            .font(AppTheme.Typography.captionEmphasis)
                            .foregroundStyle(AppTheme.Color.accent)
                    }
                    if showsChevron {
                        Image(systemName: "chevron.right")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textTertiary)
                    }
                }
                .accessibilityHidden(value == nil)
            }
        }
        .buttonStyle(QuietButtonStyle())
        .accessibilityAddTraits(isChecked ? .isSelected : [])
        .accessibilityIdentifier(accessibilityID)
    }
}
