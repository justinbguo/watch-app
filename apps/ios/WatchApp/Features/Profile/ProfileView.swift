import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showEditProfile = false
    @State private var showDeleteStepOne = false
    @State private var showDeleteStepTwo = false
    @State private var restoreMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                    headerCard
                    statsCard
                    collectionValueCard
                    subscriptionCard
                    settingsCard
                    testerCard
                }
                .padding(.horizontal, Tokens.Space.md)
                .padding(.vertical, Tokens.Space.sm)
                .padding(.bottom, Tokens.Space.md)
            }
            .watchTabBarClearance()
            .watchScreenBackground()
            .navigationTitle("Profile")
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

    private var headerCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: Tokens.Space.xxs) {
                        Text(appState.profile.resolvedDisplayName)
                            .font(Tokens.Typography.title3)
                            .foregroundStyle(Tokens.Color.textPrimary)
                            .accessibilityIdentifier("profile-display-name")
                        Text(appState.profile.resolvedHandle)
                            .font(Tokens.Typography.callout)
                            .foregroundStyle(Tokens.Color.textSecondary)
                            .accessibilityIdentifier("profile-handle")
                    }
                    Spacer()
                    Text(tierPillLabel)
                        .font(Tokens.Typography.caption)
                        .padding(.horizontal, Tokens.Space.xs)
                        .padding(.vertical, Tokens.Space.xxs)
                        .overlay(
                            Capsule()
                                .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
                        )
                        .accessibilityIdentifier("profile-tier")
                }
                if let bio = appState.profile.bio, !bio.isEmpty {
                    Text(bio)
                        .font(Tokens.Typography.body)
                        .foregroundStyle(Tokens.Color.textSecondary)
                }
                SecondaryButton(title: "Edit Profile", accessibilityID: "profile-edit") {
                    showEditProfile = true
                }
            }
        }
    }

    private var statsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                Text("Collector stats")
                    .font(Tokens.Typography.headline)
                statRow(title: "Watches", value: "\(appState.userProfile.watchCount)", id: "profile-stat-watches")
                HStack {
                    Text("Portfolio value")
                        .font(Tokens.Typography.callout)
                        .foregroundStyle(Tokens.Color.textSecondary)
                    Spacer()
                    MoneyText(cents: appState.userProfile.portfolioValueCents, font: Tokens.Typography.moneyCaption)
                        .accessibilityIdentifier("profile-stat-value")
                }
                statRow(title: "Total wears", value: "\(appState.userProfile.wearCount)", id: "profile-stat-wears")
                statRow(
                    title: "Friends invited",
                    value: appState.userProfile.friendsInvitedLabel,
                    id: "profile-stat-friends"
                )
            }
        }
    }

    private var collectionValueCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                HStack {
                    Text("Collection value")
                        .font(Tokens.Typography.headline)
                    Spacer()
                    SampleDataBadge()
                }
                MoneyText(cents: appState.collectionValueCents, font: Tokens.Typography.money)
                MoneyText(cents: appState.profitAndLossCents, font: Tokens.Typography.moneyCaption, signed: true)
                Text(
                    appState.profile.showCollectionValue
                        ? "Visible on your public profile."
                        : "Private by default. Only you can see value and P&L."
                )
                .font(Tokens.Typography.caption)
                .foregroundStyle(Tokens.Color.textSecondary)
            }
        }
    }

    private var subscriptionCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                Text("Subscription")
                    .font(Tokens.Typography.headline)
                Text(appState.entitlementState.membershipCopy)
                    .font(Tokens.Typography.callout)
                    .foregroundStyle(Tokens.Color.textSecondary)
                    .accessibilityIdentifier("profile-membership-copy")
                SecondaryButton(title: "View plans", accessibilityID: "profile-upgrade") {
                    appState.presentPaywall(.settingsUpgrade)
                }
                TextLinkButton(title: "Restore Purchases", accessibilityID: "profile-restore") {
                    appState.restorePurchases()
                    restoreMessage = "Purchases restored for this device."
                }
                if let restoreMessage {
                    Text(restoreMessage)
                        .font(Tokens.Typography.caption)
                        .foregroundStyle(Tokens.Color.textSecondary)
                }
            }
        }
    }

    private var settingsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                Text("Settings")
                    .font(Tokens.Typography.headline)
                Toggle(isOn: reminderBinding) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Daily wear reminder")
                            .font(Tokens.Typography.body)
                        Text("A quiet nudge to log the watch you wore.")
                            .font(Tokens.Typography.caption)
                            .foregroundStyle(Tokens.Color.textSecondary)
                    }
                }
                .tint(Tokens.Color.accent)
                .accessibilityIdentifier("profile-notifications")

                NavigationLink {
                    BlockedUsersView()
                } label: {
                    HStack {
                        Text("Blocked Users")
                            .font(Tokens.Typography.body)
                            .foregroundStyle(Tokens.Color.textPrimary)
                        Spacer()
                        Text("\(appState.blockedUsers.count)")
                            .font(Tokens.Typography.caption.monospacedDigit())
                            .foregroundStyle(Tokens.Color.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(Tokens.Typography.caption)
                            .foregroundStyle(Tokens.Color.textSecondary)
                    }
                    .frame(minHeight: Tokens.TapTarget.minimum)
                }
                .accessibilityIdentifier("profile-blocked-users")

                Button(role: .destructive) {
                    showDeleteStepOne = true
                } label: {
                    Text("Delete Account")
                        .font(Tokens.Typography.headline)
                        .foregroundStyle(Tokens.Color.negative)
                        .frame(maxWidth: .infinity, minHeight: Tokens.TapTarget.minimum)
                }
                .accessibilityIdentifier("profile-delete-account")
            }
        }
    }

    private var testerCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                Text("Tester / Demo Controls")
                    .font(Tokens.Typography.headline)
                    .foregroundStyle(Tokens.Color.textPrimary)
                    .accessibilityIdentifier("profile-tester")
                Text("Feed lock")
                    .font(Tokens.Typography.caption)
                    .foregroundStyle(Tokens.Color.textSecondary)
                HStack(spacing: Tokens.Space.xs) {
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
                    .font(Tokens.Typography.caption)
                    .foregroundStyle(Tokens.Color.textSecondary)
                HStack(spacing: Tokens.Space.xs) {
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
                HStack(spacing: Tokens.Space.xs) {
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

    private func statRow(title: String, value: String, id: String) -> some View {
        HStack {
            Text(title)
                .font(Tokens.Typography.callout)
                .foregroundStyle(Tokens.Color.textSecondary)
            Spacer()
            Text(value)
                .font(Tokens.Typography.headline.monospacedDigit())
                .foregroundStyle(Tokens.Color.textPrimary)
                .accessibilityIdentifier(id)
        }
    }

    private func testerChip(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Text(title)
                .font(Tokens.Typography.caption)
                .foregroundStyle(Tokens.Color.textPrimary)
                .padding(.horizontal, Tokens.Space.xs)
                .frame(maxWidth: .infinity, minHeight: Tokens.TapTarget.minimum)
                .background(Tokens.Color.background)
                .overlay(
                    RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                        .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
                )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}
