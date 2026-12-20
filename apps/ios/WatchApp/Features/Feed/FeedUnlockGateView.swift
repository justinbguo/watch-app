import SwiftUI

struct FeedUnlockGateView: View {
    let joinedCount: Int
    private let requiredCount = 3

    var body: some View {
        VStack(spacing: Tokens.Space.lg) {
            Spacer()
            OverlineLabel(text: "Social")
            Text("Invite 3 friends to unlock the feed")
                .font(Tokens.Typography.title)
                .multilineTextAlignment(.center)
                .foregroundStyle(Tokens.Color.textPrimary)
            Text("\(joinedCount) of \(requiredCount) friends joined")
                .font(Tokens.Typography.headline.monospacedDigit())
                .foregroundStyle(Tokens.Color.accent)
                .accessibilityLabel("\(joinedCount) of \(requiredCount) friends joined")

            ProgressTrack(progress: Double(joinedCount) / Double(requiredCount))
                .padding(.horizontal, Tokens.Space.xl)

            Text("Only friends who install and sign up count toward the unlock.")
                .font(Tokens.Typography.callout)
                .foregroundStyle(Tokens.Color.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Tokens.Space.lg)

            PrimaryButton(title: "Share invite link") {
                // Live share sheet lands with invite links.
            }
            .padding(.horizontal, Tokens.Space.lg)
            Spacer()
        }
        .padding(Tokens.Space.md)
    }
}
