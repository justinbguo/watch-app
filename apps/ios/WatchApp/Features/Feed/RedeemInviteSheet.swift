import SwiftUI

struct RedeemInviteSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss
    @State private var code = ""
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            HStack {
                Text("Redeem a friend's code")
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                CloseIconButton(accessibilityID: "feed-redeem-close") { close() }
            }

            Text("Enter the code a collector shared with you. Each unique code counts as one friend joined.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            LabeledField(
                title: "Friend's invite code",
                text: $code,
                accessibilityID: "feed-redeem-code-field"
            )

            if let errorMessage {
                Text(errorMessage)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.negative)
                    .accessibilityIdentifier("feed-redeem-error")
            }

            PrimaryButton(title: "Redeem code", accessibilityID: "feed-redeem-submit") {
                redeem()
            }
        }
    }

    private func redeem() {
        do {
            try appState.redeemFriendCode(code)
            close()
        } catch InviteRedeemError.emptyCode {
            errorMessage = "Enter a friend's invite code."
        } catch InviteRedeemError.ownCode {
            errorMessage = "That is your own invite code."
        } catch InviteRedeemError.alreadyRedeemed {
            errorMessage = "That code is already redeemed."
        } catch {
            errorMessage = "Could not redeem that code."
        }
    }

    private func close() {
        WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
    }
}
