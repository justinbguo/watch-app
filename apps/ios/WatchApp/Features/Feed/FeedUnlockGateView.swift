import SwiftUI

struct FeedUnlockGateView: View {
    let joinedCount: Int
    private let requiredCount = 3

    var body: some View {
        VStack(spacing: Tokens.Space.lg) {
            Spacer()
            Text("Invite 3 friends to unlock the feed")
                .font(Tokens.Typography.title)
                .multilineTextAlignment(.center)
            Text("\(joinedCount) of \(requiredCount) friends joined")
                .font(Tokens.Typography.headline)
                .foregroundStyle(Tokens.Color.accent)
                .accessibilityLabel("\(joinedCount) of \(requiredCount) friends joined")

            ProgressView(value: Double(joinedCount), total: Double(requiredCount))
                .tint(Tokens.Color.accent)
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
