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
            VStack(alignment: .leading, spacing: Tokens.Space.lg) {
                Card {
                    VStack(alignment: .leading, spacing: Tokens.Space.md) {
                        OverlineLabel(text: "Social")
                        Text("Invite 3 friends to unlock the feed")
                            .font(Tokens.Typography.title)
                            .foregroundStyle(Tokens.Color.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Wrist shots, ratings, and notes from collectors you trust. The feed opens after three friends join.")
                            .font(Tokens.Typography.body)
                            .foregroundStyle(Tokens.Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        Text("\(joinedCount) of \(requiredCount) friends joined")
                            .font(Tokens.Typography.headline.monospacedDigit())
                            .foregroundStyle(Tokens.Color.accent)
                            .accessibilityIdentifier("feed-progress")
                            .accessibilityLabel("\(joinedCount) of \(requiredCount) friends joined")

                        inviteSlots

                        ProgressTrack(progress: Double(joinedCount) / Double(requiredCount))

                        Text("Only friends who install and sign up count toward the unlock.")
                            .font(Tokens.Typography.callout)
                            .foregroundStyle(Tokens.Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                        OverlineLabel(text: "Your invite code")
                        Text(appState.profile.inviteCode.uppercased())
                            .font(Tokens.Typography.largeTitle.monospaced())
                            .foregroundStyle(Tokens.Color.textPrimary)
                            .accessibilityIdentifier("feed-invite-code")
                            .textSelection(.enabled)

                        ShareLink(item: appState.inviteShareText) {
                            Text("Share invite")
                                .font(Tokens.Typography.headline)
                                .foregroundStyle(Tokens.Color.background)
                                .frame(maxWidth: .infinity, minHeight: Tokens.TapTarget.minimum)
                                .background(Tokens.Color.textPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous))
                        }
                        .accessibilityIdentifier("feed-share-invite")
                        .simultaneousGesture(TapGesture().onEnded {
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
                                .font(Tokens.Typography.caption)
                                .foregroundStyle(Tokens.Color.textSecondary)
                                .accessibilityIdentifier("feed-copied")
                        }

                        TextLinkButton(title: "Redeem a Friend's Code", accessibilityID: "feed-redeem") {
                            showRedeem = true
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(Tokens.Space.md)
            .padding(.bottom, Tokens.Space.xxxl)
        }
        .safeAreaInset(edge: .bottom) {
            Color.clear.frame(height: Tokens.Space.lg)
        }
        .sheet(isPresented: $showRedeem) {
            RedeemInviteSheet()
        }
    }

    private var inviteSlots: some View {
        HStack(spacing: Tokens.Space.sm) {
            ForEach(0..<requiredCount, id: \.self) { index in
                VStack(spacing: Tokens.Space.xs) {
                    Circle()
                        .fill(index < joinedCount ? Tokens.Color.textPrimary : Tokens.Color.surface)
                        .overlay(
                            Circle()
                                .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
                        )
                        .overlay(
                            Text("\(index + 1)")
                                .font(Tokens.Typography.caption.monospacedDigit())
                                .foregroundStyle(index < joinedCount ? Tokens.Color.background : Tokens.Color.textSecondary)
                        )
                        .frame(width: 36, height: 36)
                    Text(index < joinedCount ? "Joined" : "Open")
                        .font(Tokens.Typography.caption)
                        .foregroundStyle(Tokens.Color.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("feed-slot-\(index + 1)")
            }
        }
        .accessibilityElement(children: .contain)
    }
}
