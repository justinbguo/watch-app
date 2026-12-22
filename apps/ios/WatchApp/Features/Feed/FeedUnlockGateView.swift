import SwiftUI
import UIKit

struct FeedUnlockGateView: View {
    @EnvironmentObject private var appState: AppState
    @State private var copied = false
    @State private var showRedeem = false

    private var joinedCount: Int { appState.acceptedInviteCount }
    private var requiredCount: Int { appState.inviteGate.requiredCount }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                    Text("Invite 3 friends to unlock the feed")
                        .font(AppTheme.Typography.title)
                        .tracking(AppTheme.Tracking.title)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Wrist shots, ratings, and notes from collectors you trust. The feed opens after three friends join.")
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("\(joinedCount) of \(requiredCount) friends joined")
                        .font(AppTheme.Typography.mono(size: 17, weight: .medium))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.accent)
                        .accessibilityIdentifier("feed-progress")
                        .accessibilityLabel("\(joinedCount) of \(requiredCount) friends joined")

                    inviteSlots

                    ProgressTrack(progress: Double(joinedCount) / Double(requiredCount))

                    Text("Only friends who install and sign up count toward the unlock.")
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HairlineDivider()

                VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                    Text("Your invite code")
                        .font(AppTheme.Typography.captionEmphasis)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                    Text(appState.profile.inviteCode.uppercased())
                        .font(AppTheme.Typography.mono(size: 22, weight: .bold))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .accessibilityIdentifier("feed-invite-code")
                        .textSelection(.enabled)

                    ShareLink(item: appState.inviteShareText) {
                        SoftEnamelLabel(content: .text("Share invite"), size: .primary, kind: .emerald)
                            .padding(.horizontal, AppTheme.Layout.buttonHorizontalPadding)
                            .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.button)
                    }
                    .buttonStyle(SoftEnamelButtonStyle(kind: .emerald, shape: .roundedRect(AppTheme.Radius.md)))
                    .accessibilityIdentifier("feed-share-invite")
                    .simultaneousGesture(TapGesture().onEnded {
                        Haptics.mediumImpact()
                        appState.trackShareInvite()
                    })

                    SecondaryButton(
                        title: copied ? "Copied" : "Copy Invite Code",
                        accessibilityID: "feed-copy-invite"
                    ) {
                        UIPasteboard.general.string = appState.profile.inviteCode
                        copied = true
                        appState.trackShareInvite()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                            copied = false
                        }
                    }

                    if copied {
                        Text("Invite code copied")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .accessibilityIdentifier("feed-copied")
                    }

                    TextLinkButton(title: "Redeem a Friend's Code", accessibilityID: "feed-redeem") {
                        showRedeem = true
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.sm)
        }
        .scrollIndicators(.hidden)
        .watchTabBarClearance()
        .customPopup(
            isPresented: $showRedeem,
            style: .fullCard,
            accessibilityID: "feed-redeem-popup",
            closeAccessibilityID: "feed-redeem-popup-close",
            showsCloseButton: false
        ) {
            RedeemInviteSheet()
        }
    }

    private var inviteSlots: some View {
        HStack(spacing: AppTheme.Space.sm) {
            ForEach(0..<requiredCount, id: \.self) { index in
                VStack(spacing: AppTheme.Space.xs) {
                    Circle()
                        .fill(index < joinedCount ? AppTheme.Color.buttonFill : AppTheme.Color.surfaceSecondary)
                        .overlay(
                            Text("\(index + 1)")
                                .font(AppTheme.Typography.caption.monospacedDigit())
                                .foregroundStyle(index < joinedCount ? AppTheme.Color.buttonLabel : AppTheme.Color.textSecondary)
                        )
                        .frame(width: 32, height: 32)
                    Text(index < joinedCount ? "Joined" : "Open")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("feed-slot-\(index + 1)")
            }
        }
        .accessibilityElement(children: .contain)
    }
}
