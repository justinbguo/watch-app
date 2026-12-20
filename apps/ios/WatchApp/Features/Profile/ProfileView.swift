import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showEditProfile = false
    @State private var showDeleteStepOne = false
    @State private var showDeleteStepTwo = false
    @State private var restoreMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                TabScreenHeader(
                    title: "Profile",
                    accessibilityID: "tab-header-profile"
                )
                ScrollView {
                    VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                        header
                        collectionSection
                        membershipSection
                        goalSection
                        settingsSection
                        testerSection
                        accountSection
                    }
                    .padding(.bottom, AppTheme.Space.md)
                }
                .watchTabBarClearance()
            }
            .watchScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showEditProfile) {
                EditProfileSheet()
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
                Text("This cannot be undone. Watch App returns to the opening screen.")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                    Text(appState.profile.resolvedDisplayName)
                        .font(AppTheme.Typography.title)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .accessibilityIdentifier("profile-display-name")
                    Text(appState.profile.resolvedHandle)
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .accessibilityIdentifier("profile-handle")
                }
                Spacer()
                Text(tierPillLabel)
                    .font(AppTheme.Typography.captionEmphasis)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .accessibilityIdentifier("profile-tier")
            }
            if let bio = appState.profile.bio, !bio.isEmpty {
                Text(bio)
                    .font(AppTheme.Typography.body)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
            Button {
                Haptics.lightImpact()
                showEditProfile = true
            } label: {
                Text("Edit Profile")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.accent)
                    .frame(minHeight: AppTheme.TapTarget.minimum, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("profile-edit")
        }
        .padding(.horizontal, AppTheme.Space.md)
    }

    private var collectionSection: some View {
        GroupedSection(title: "Collection") {
            GroupedRow(title: "Watches") {
                Text("\(appState.userProfile.watchCount)")
                    .font(AppTheme.Typography.mono(size: 17, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityIdentifier("profile-stat-watches")
            }
            GroupedRow(title: "Portfolio value", subtitle: "Sample data") {
                MoneyText(cents: appState.userProfile.portfolioValueCents, font: AppTheme.Typography.moneyCaption)
                    .accessibilityIdentifier("profile-stat-value")
            }
            GroupedRow(title: "Total wears") {
                Text("\(appState.userProfile.wearCount)")
                    .font(AppTheme.Typography.mono(size: 17, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityIdentifier("profile-stat-wears")
            }
            GroupedRow(title: "Friends invited") {
                Text(appState.userProfile.friendsInvitedLabel)
                    .font(AppTheme.Typography.mono(size: 17, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityIdentifier("profile-stat-friends")
            }
            GroupedRow(
                title: "Collection value",
                subtitle: appState.profile.showCollectionValue
                    ? "Visible on your public profile."
                    : "Private by default. Only you can see value and P&L.",
                showsDivider: false
            ) {
                VStack(alignment: .trailing, spacing: 2) {
                    MoneyText(cents: appState.collectionValueCents, font: AppTheme.Typography.moneyCaption)
                    MoneyText(cents: appState.profitAndLossCents, font: AppTheme.Typography.caption, signed: true)
                }
            }
        }
    }

    private var membershipSection: some View {
        GroupedSection(title: "Membership") {
            GroupedRow(
                title: "Plan",
                subtitle: appState.entitlementState.membershipCopy
            ) {
                EmptyView()
            }
            .accessibilityIdentifier("profile-membership-copy")

            Button {
                Haptics.lightImpact()
                appState.presentPaywall(.settingsUpgrade)
            } label: {
                GroupedRow(title: "View plans") {
                    Image(systemName: "chevron.right")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textTertiary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("profile-upgrade")

            Button {
                Haptics.lightImpact()
                appState.restorePurchases()
                restoreMessage = "Purchases restored for this device."
            } label: {
                GroupedRow(
                    title: "Restore Purchases",
                    subtitle: restoreMessage,
                    showsDivider: false
                ) {
                    EmptyView()
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("profile-restore")
        }
    }

    private var goalSection: some View {
        GroupedSection(title: "Collecting goal") {
            GroupedRow(title: "Watches owned", subtitle: goalOwnedCopy, showsDivider: hasGoalDetails) {
                EmptyView()
            }
            if let makers = goalMakersCopy {
                GroupedRow(title: "Favorite makers", subtitle: makers, showsDivider: appState.onboarding.answers.yearlyCollectTarget != nil || appState.onboarding.answers.priceRange != nil) {
                    EmptyView()
                }
            }
            if let price = appState.onboarding.answers.priceRange, !price.isEmpty {
                GroupedRow(title: "Typical price", subtitle: price, showsDivider: appState.onboarding.answers.yearlyCollectTarget != nil) {
                    EmptyView()
                }
            }
            if let target = appState.onboarding.answers.yearlyCollectTarget, !target.isEmpty {
                GroupedRow(title: "This year", subtitle: target, showsDivider: false) {
                    EmptyView()
                }
            }
        }
        .accessibilityIdentifier("profile-goal-summary")
    }

    private var settingsSection: some View {
        GroupedSection(title: "Settings") {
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
            .accessibilityIdentifier("profile-notifications")

            HairlineDivider()
                .padding(.leading, AppTheme.Space.md)

            NavigationLink {
                BlockedUsersView()
            } label: {
                GroupedRow(title: "Blocked Users", showsDivider: false) {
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
                    testerChip("Standard", id: "tester-tier-standard") {
                        appState.setTesterPlan(.standardAnnual)
                    }
                    testerChip("Premium", id: "tester-tier-premium") {
                        appState.setTesterPlan(.premiumAnnual)
                    }
                }
                HStack(spacing: AppTheme.Space.xs) {
                    testerChip("Standard 35%", id: "tester-tier-standard-rescue") {
                        appState.setTesterPlan(.standardAnnual, offer: .rescue)
                    }
                    testerChip("Premium 35%", id: "tester-tier-premium-rescue") {
                        appState.setTesterPlan(.premiumAnnual, offer: .rescue)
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
            .padding(.bottom, AppTheme.Space.sm)
            .accessibilityIdentifier("profile-tester")
        }
    }

    private var accountSection: some View {
        GroupedSection(title: "Account") {
            Button(role: .destructive) {
                showDeleteStepOne = true
            } label: {
                GroupedRow(title: "Delete Account", titleColor: AppTheme.Color.negative, showsDivider: false) {
                    EmptyView()
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("profile-delete-account")
        }
    }

    private var reminderBinding: Binding<Bool> {
        Binding(
            get: { appState.dailyWearReminderEnabled },
            set: { appState.setDailyWearReminder($0) }
        )
    }

    private var tierPillLabel: String {
        if appState.entitlementState.isRescueOffer {
            return "\(appState.entitlementState.plan.displayName) rescue"
        }
        return appState.entitlementState.plan.displayName
    }

    private var hasGoalDetails: Bool {
        let answers = appState.onboarding.answers
        return !(answers.favoriteMakers.isEmpty
            && (answers.priceRange ?? "").isEmpty
            && (answers.yearlyCollectTarget ?? "").isEmpty)
    }

    private var goalOwnedCopy: String {
        if let count = appState.onboarding.answers.watchCount, !count.isEmpty {
            return count
        }
        return "No onboarding answers saved yet."
    }

    private var goalMakersCopy: String? {
        let makers = appState.onboarding.answers.favoriteMakers
        guard !makers.isEmpty else { return nil }
        return makers.joined(separator: ", ")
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
                .background(AppTheme.Color.surfaceSecondary)
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}
