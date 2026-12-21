import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var appState: AppState
    @State private var presentedSheet: ProfilePresentedSheet?
    @State private var showDeleteStepOne = false
    @State private var showDeleteStepTwo = false
    @State private var restoreMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                TabScreenHeader(
                    title: "Your",
                    accessibilityID: "tab-header-profile",
                    secondaryTitle: "Profile"
                )
                ScrollView {
                    VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                        summaryHeader
                        accountSignInSection
                        collectionSection
                        preferencesSection
                        accountSection
                        testerSection
                    }
                    .padding(.bottom, AppTheme.Layout.tabBarClearance)
                }
                .contentMargins(.bottom, AppTheme.Space.sm, for: .scrollContent)
            }
            .watchScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $presentedSheet) { sheet in
                switch sheet {
                case .editProfile:
                    EditProfileSheet()
                        .environmentObject(appState)
                }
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
                    appState.deleteAccount()
                }
                .accessibilityIdentifier("profile-delete-confirm")
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This cannot be undone. TimeBox returns to the opening screen.")
            }
        }
    }

    private var summaryHeader: some View {
        HStack(alignment: .center, spacing: AppTheme.Space.sm) {
            avatar
            VStack(alignment: .leading, spacing: 2) {
                Text(appState.profile.resolvedDisplayName)
                    .font(AppTheme.Typography.headline)
                    .tracking(AppTheme.Tracking.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityIdentifier("profile-display-name")
                Text(planLabel)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .accessibilityIdentifier("profile-membership-copy")
                Text(appState.profile.resolvedHandle)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textTertiary)
                    .accessibilityIdentifier("profile-handle")
            }
            Spacer(minLength: AppTheme.Space.sm)
            Button {
                Haptics.lightImpact()
                appState.presentPaywall(.settingsUpgrade)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Upgrade")
                        .font(AppTheme.Typography.captionEmphasis)
                }
                .foregroundStyle(AppTheme.Color.buttonLabel)
                .padding(.horizontal, AppTheme.Space.sm)
                .frame(minHeight: 36)
                .background(AppTheme.Color.buttonFill)
                .clipShape(Capsule())
            }
            .buttonStyle(TactileButtonStyle())
            .accessibilityIdentifier("profile-upgrade")
            .accessibilityLabel("Upgrade")
        }
        .padding(.horizontal, AppTheme.Space.md)
        .accessibilityElement(children: .contain)
    }

    private var avatar: some View {
        ZStack {
            Circle()
                .fill(AppTheme.Color.accentMuted)
            Text(avatarInitials)
                .font(AppTheme.Typography.headline)
                .foregroundStyle(AppTheme.Color.accent)
        }
        .frame(width: 56, height: 56)
        .accessibilityHidden(true)
    }

    private var accountSignInSection: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            GroupedSection(title: "Your account") {
                Button {
                    Haptics.lightImpact()
                    appState.toggleAppleSignIn()
                } label: {
                    GroupedRow(
                        title: appState.preferences.signedInWithApple ? "Signed in with Apple" : "Continue with Apple",
                        systemImage: "apple.logo"
                    ) {
                        Image(systemName: "chevron.right")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textTertiary)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("profile-continue-apple")

                Button {
                    Haptics.lightImpact()
                    appState.toggleGoogleSignIn()
                } label: {
                    GroupedRow(
                        title: appState.preferences.signedInWithGoogle ? "Signed in with Google" : "Continue with Google",
                        leadingAccessory: AnyView(GoogleGMark(size: 22)),
                        showsDivider: false
                    ) {
                        Image(systemName: "chevron.right")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textTertiary)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("profile-continue-google")
            }

            Text("By continuing you agree to the Terms and Privacy Policy.")
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, AppTheme.Space.md)
        }
    }

    private var collectionSection: some View {
        GroupedSection(title: "Collection") {
            GroupedRow(title: "Watches", systemImage: "applewatch") {
                Text("\(appState.userProfile.watchCount)")
                    .font(AppTheme.Typography.mono(size: 17, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityIdentifier("profile-stat-watches")
            }
            GroupedRow(
                title: "Portfolio value",
                subtitle: appState.watches.isEmpty ? nil : "Sample data",
                systemImage: "chart.line.uptrend.xyaxis"
            ) {
                MoneyText(cents: appState.userProfile.portfolioValueCents, font: AppTheme.Typography.moneyCaption)
                    .accessibilityIdentifier("profile-stat-value")
            }
            GroupedRow(title: "Total wears", systemImage: "clock") {
                Text("\(appState.userProfile.wearCount)")
                    .font(AppTheme.Typography.mono(size: 17, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityIdentifier("profile-stat-wears")
            }
            GroupedRow(title: "Friends invited", systemImage: "person.2", showsDivider: false) {
                Text(appState.userProfile.friendsInvitedLabel)
                    .font(AppTheme.Typography.mono(size: 17, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityIdentifier("profile-stat-friends")
            }
        }
    }

    private var preferencesSection: some View {
        GroupedSection(title: "Preferences") {
            Toggle(isOn: hapticsBinding) {
                HStack(spacing: AppTheme.Space.sm) {
                    Image(systemName: "waveform")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppTheme.Color.accent)
                        .frame(width: 28, height: 28)
                    Text("Haptics")
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                }
            }
            .tint(AppTheme.Color.accent)
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.sm)
            .accessibilityIdentifier("profile-haptics")

            HairlineDivider()
                .padding(.leading, 52)

            NavigationLink {
                CurrencySettingsView()
            } label: {
                GroupedRow(title: "Currency", systemImage: "dollarsign.circle") {
                    HStack(spacing: AppTheme.Space.xs) {
                        Text(appState.preferences.currencyCode)
                            .font(AppTheme.Typography.mono(size: 15, weight: .medium))
                            .tracking(AppTheme.Tracking.numeric)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textTertiary)
                    }
                }
            }
            .accessibilityIdentifier("profile-currency")

            NavigationLink {
                AppearanceSettingsView()
            } label: {
                GroupedRow(title: "Appearance", systemImage: "circle.lefthalf.filled") {
                    HStack(spacing: AppTheme.Space.xs) {
                        Text(appState.preferences.appearance.displayName)
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textTertiary)
                    }
                }
            }
            .accessibilityIdentifier("profile-appearance")

            NavigationLink {
                NotificationSettingsView()
            } label: {
                GroupedRow(title: "Notifications", systemImage: "bell") {
                    Image(systemName: "chevron.right")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textTertiary)
                }
            }
            .accessibilityIdentifier("profile-notifications")

            Button {
                Haptics.lightImpact()
                appState.restorePurchases()
                restoreMessage = "Purchases restored for this device."
            } label: {
                GroupedRow(
                    title: "Restore Purchases",
                    subtitle: restoreMessage,
                    systemImage: "arrow.clockwise",
                    showsDivider: false
                ) {
                    Image(systemName: "chevron.right")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textTertiary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("profile-restore")
        }
    }

    private var accountSection: some View {
        GroupedSection(title: "Account") {
            Button {
                Haptics.lightImpact()
                presentedSheet = .editProfile
            } label: {
                GroupedRow(title: "Edit Profile", systemImage: "pencil") {
                    Image(systemName: "chevron.right")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textTertiary)
                }
            }
            .buttonStyle(.plain)
            .contentShape(Rectangle())
            .accessibilityIdentifier("profile-edit")

            NavigationLink {
                BlockedUsersView()
            } label: {
                GroupedRow(title: "Blocked Users", systemImage: "hand.raised") {
                    HStack(spacing: AppTheme.Space.xs) {
                        Text("\(appState.blockedUsers.count)")
                            .font(AppTheme.Typography.caption.monospacedDigit())
                            .foregroundStyle(AppTheme.Color.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textTertiary)
                    }
                }
            }
            .accessibilityIdentifier("profile-blocked-users")

            Button(role: .destructive) {
                showDeleteStepOne = true
            } label: {
                GroupedRow(
                    title: "Delete Account",
                    systemImage: "trash",
                    titleColor: AppTheme.Color.negative,
                    showsDivider: false
                ) {
                    EmptyView()
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("profile-delete-account")
        }
    }

    private var testerSection: some View {
        GroupedSection(title: "Tester controls") {
            VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                Text("Feed lock")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                HStack(spacing: AppTheme.Space.xs) {
                    testerChip("0/3 Locked", id: "tester-feed-0") {
                        appState.setTesterFeedProgress(0)
                    }
                    testerChip("2/3 Almost", id: "tester-feed-2") {
                        appState.setTesterFeedProgress(2)
                    }
                    testerChip("3/3 Unlocked", id: "tester-feed-3") {
                        appState.setTesterFeedProgress(3)
                    }
                }

                Text("Subscription tier")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                HStack(spacing: AppTheme.Space.xs) {
                    testerChip("Free", id: "tester-tier-free") {
                        appState.setTesterPlan(.free)
                    }
                    testerChip("Monthly", id: "tester-tier-monthly") {
                        appState.setTesterPlan(.standardMonthly)
                    }
                    testerChip("Annual", id: "tester-tier-annual") {
                        appState.setTesterPlan(.standardAnnual)
                    }
                }
                HStack(spacing: AppTheme.Space.xs) {
                    testerChip("Annual 35%", id: "tester-tier-annual-rescue") {
                        appState.setTesterPlan(.standardAnnual, offer: .rescue)
                    }
                    testerChip("Premium", id: "tester-tier-premium") {
                        appState.setTesterPlan(.premiumAnnual)
                    }
                }

                SecondaryButton(title: "Load Demo Collection", accessibilityID: "tester-load-demo") {
                    appState.loadDemoCollectionFromProfile()
                }
                SecondaryButton(title: "Reset to Onboarding", accessibilityID: "tester-reset-onboarding") {
                    appState.resetToOnboarding()
                }
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.sm)
        }
    }

    private var hapticsBinding: Binding<Bool> {
        Binding(
            get: { appState.preferences.hapticsEnabled },
            set: { appState.setHapticsEnabled($0) }
        )
    }

    private var planLabel: String {
        if appState.entitlementState.isRescueOffer {
            return "\(appState.entitlementState.plan.profilePlanLabel) rescue"
        }
        return appState.entitlementState.plan.profilePlanLabel
    }

    private var avatarInitials: String {
        let name = appState.profile.resolvedDisplayName
        let parts = name.split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }
        if letters.isEmpty {
            return "C"
        }
        return String(letters).uppercased()
    }

    private func testerChip(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Text(title)
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .padding(.horizontal, AppTheme.Space.xs)
                .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.minimum)
                .background(AppTheme.Color.surface)
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}
