import SwiftUI
import UIKit

struct FeedUnlockGateView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var copied = false
    @State private var showRedeem = false

    private var joinedCount: Int { appState.acceptedInviteCount }

    var body: some View {
        ViewThatFits(in: .vertical) {
            gateContent
            ScrollView {
                gateContent
            }
            .scrollIndicators(.hidden)
        }
        .scrollIndicators(.hidden)
        .customPopup(
            isPresented: $showRedeem,
            style: .card,
            accessibilityID: "feed-redeem-popup",
            closeAccessibilityID: "feed-redeem-popup-close",
            showsCloseButton: false
        ) {
            RedeemInviteSheet()
        }
        .task(id: appState.isFeedUnlocked) {
            guard appState.isFeedUnlocked else { return }
            showRedeem = false
            Haptics.success()
            try? await Task.sleep(for: CollectorPassTray.unlockedHold)
            if !Task.isCancelled { close() }
        }
    }

    private var gateContent: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            header
            pyramidSlots
            inviteCodeRow
            shareInviteButton
            redeemButton
            #if DEBUG
            simulateJoinButton
            #endif
        }
        .padding(.horizontal, AppTheme.Space.lg)
        .padding(.top, AppTheme.Space.md)
        .padding(.bottom, AppTheme.Space.md + homeIndicatorInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "feed-invite-tray")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            HStack(alignment: .center, spacing: AppTheme.Space.sm) {
                Text(appState.isFeedUnlocked ? CollectorPassTray.unlockedTitle : CollectorPassTray.title)
                    .font(AppTheme.Typography.title3)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                CloseIconButton(accessibilityID: "feed-invite-close") {
                    close()
                }
            }
            Text(appState.isFeedUnlocked ? CollectorPassTray.unlockedSubtitle : CollectorPassTray.subtitle)
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.9)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var pyramidSlots: some View {
        HStack(alignment: .bottom, spacing: AppTheme.Space.sm) {
            ForEach(CollectorPassSlot.pyramidDisplayOrder) { slot in
                slotCard(slot)
                    .offset(y: slot.isApex ? -AppTheme.InviteTray.apexLift : 0)
            }
        }
        .padding(.top, AppTheme.InviteTray.apexLift)
        .accessibilityElement(children: .contain)
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "feed-invite-pyramid")
        }
    }

    private func slotCard(_ slot: CollectorPassSlot) -> some View {
        let joined = slot.isJoined(joinedCount: joinedCount)
        let circle = slot.isApex ? AppTheme.InviteTray.apexCircle : AppTheme.InviteTray.slotCircle
        return VStack(spacing: AppTheme.Space.xs) {
            ZStack {
                if joined {
                    Circle()
                        .fill(AppTheme.Color.inviteTrayJoinedFill)
                    Image(systemName: "checkmark")
                        .font(.system(size: slot.isApex ? 16 : 14, weight: .semibold))
                        .foregroundStyle(AppTheme.Color.inviteTrayJoinedInk)
                } else {
                    Circle()
                        .strokeBorder(
                            AppTheme.InviteTray.slotStroke(for: colorScheme, apex: slot.isApex),
                            style: StrokeStyle(
                                lineWidth: 1,
                                dash: slot.isApex ? AppTheme.InviteTray.apexDash : AppTheme.InviteTray.dash
                            )
                        )
                    Image(systemName: "plus")
                        .font(.system(size: slot.isApex ? 16 : 14, weight: .medium))
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
            }
            .frame(width: circle, height: circle)

            Text(slot.label)
                .font(AppTheme.Typography.inviteTraySlot)
                .tracking(AppTheme.Tracking.tight)
                .foregroundStyle(joined ? AppTheme.Color.textPrimary : AppTheme.Color.textSecondary)
                .lineLimit(1)
                .accessibilityValue(joined ? "joined" : "open")
        }
        .frame(maxWidth: .infinity)
        .frame(height: slot.isApex ? AppTheme.InviteTray.apexSlotHeight : AppTheme.InviteTray.flankSlotHeight)
        .overlay {
            RoundedRectangle(cornerRadius: AppTheme.InviteTray.slotRadius, style: .continuous)
                .strokeBorder(
                    AppTheme.InviteTray.slotStroke(for: colorScheme, apex: slot.isApex),
                    style: StrokeStyle(
                        lineWidth: slot.isApex ? 1.25 : 1,
                        dash: slot.isApex ? AppTheme.InviteTray.apexDash : AppTheme.InviteTray.dash
                    )
                )
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(slot.accessibilityID)
    }

    private var inviteCodeRow: some View {
        HStack(spacing: AppTheme.Space.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text(CollectorPassTray.yourCodeLabel)
                    .font(AppTheme.Typography.inviteTrayCodeLabel)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                Text(appState.profile.inviteCode.uppercased())
                    .font(AppTheme.Typography.mono(size: 16, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityIdentifier("feed-invite-code")
                    .textSelection(.enabled)
            }
            Spacer(minLength: 0)
            Button {
                UIPasteboard.general.string = appState.profile.inviteCode
                copied = true
                Haptics.lightImpact()
                appState.trackShareInvite()
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                    copied = false
                }
            } label: {
                HairlineGhostLabel(
                    content: .iconAndText(
                        icon: copied ? "checkmark" : "doc.on.doc",
                        title: copied ? CollectorPassTray.copiedTitle : CollectorPassTray.copyTitle
                    ),
                    size: .compact
                )
                .padding(.horizontal, AppTheme.HairlineGhost.compactHorizontalPadding)
                .frame(minHeight: AppTheme.HairlineGhost.compactHeight)
            }
            .buttonStyle(HairlineGhostButtonStyle(shape: .capsule, expandsHitTarget: true))
            .accessibilityIdentifier("feed-copy-invite")
            .accessibilityLabel(copied ? CollectorPassTray.copiedTitle : CollectorPassTray.copyTitle)
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.sm)
        .overlay {
            RoundedRectangle(cornerRadius: AppTheme.InviteTray.slotRadius, style: .continuous)
                .strokeBorder(
                    AppTheme.InviteTray.slotStroke(for: colorScheme, apex: false),
                    lineWidth: 1
                )
        }
        .accessibilityElement(children: .contain)
    }

    private var shareInviteButton: some View {
        ShareLink(item: appState.inviteShareText) {
            HStack(spacing: AppTheme.Space.xs) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 16, weight: .semibold))
                    .offset(SoftEnamelGlyph.opticalOffset(for: "square.and.arrow.up"))
                Text(CollectorPassTray.shareTitle)
                    .font(AppTheme.Typography.headline)
                    .tracking(AppTheme.Tracking.headline)
            }
            .foregroundStyle(AppTheme.Color.inviteTrayShareInk)
            .frame(maxWidth: .infinity, minHeight: AppTheme.InviteTray.shareHeight)
            .background(AppTheme.Color.inviteTrayShareFill)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.InviteTray.shareRadius, style: .continuous))
        }
        .buttonStyle(SoftEnamelTextButtonStyle())
        .accessibilityIdentifier("feed-share-invite")
        .accessibilityLabel(CollectorPassTray.shareTitle)
        .simultaneousGesture(TapGesture().onEnded {
            Haptics.mediumImpact()
            appState.trackShareInvite()
        })
    }

    private var redeemButton: some View {
        Button {
            Haptics.lightImpact()
            showRedeem = true
        } label: {
            Text(CollectorPassTray.redeemTitle)
                .font(AppTheme.Typography.inviteTrayRedeem)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.minimum)
        }
        .buttonStyle(SoftEnamelTextButtonStyle())
        .accessibilityIdentifier("feed-redeem")
    }

    #if DEBUG
    /// Runs the real invite path one friend at a time. Never in a release build.
    private var simulateJoinButton: some View {
        Button {
            Haptics.lightImpact()
            withAnimation(AppTheme.Motion.snappy) {
                appState.simulateFriendJoined()
            }
        } label: {
            Text("Test: simulate a friend joining")
                .font(AppTheme.Typography.inviteTrayRedeem)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.minimum)
        }
        .buttonStyle(SoftEnamelTextButtonStyle())
        .disabled(appState.isFeedUnlocked)
        .accessibilityIdentifier("tester-simulate-friend")
    }
    #endif

    private func close() {
        WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
    }

    /// Overlay ignores the bottom safe area so the tray can sit flush with the
    /// physical screen edge. Read the home-indicator inset from the key window
    /// so Redeem stays above that region.
    private var homeIndicatorInset: CGFloat {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap(\.windows)
        return windows.first(where: \.isKeyWindow)?.safeAreaInsets.bottom
            ?? windows.first?.safeAreaInsets.bottom
            ?? 0
    }
}
