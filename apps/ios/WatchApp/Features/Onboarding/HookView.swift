import SwiftUI

struct HookView: View {
    var onGetStarted: () -> Void
    var onExploreDemo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.lg) {
            Spacer()
            OverlineLabel(text: "Watch App")
            Text("See what your collection is worth")
                .font(Tokens.Typography.display)
                .foregroundStyle(Tokens.Color.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("hook-title")
            Text("Photograph a watch, confirm the reference, and start a private portfolio in under a minute.")
                .font(Tokens.Typography.body)
                .foregroundStyle(Tokens.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            PrimaryButton(title: "Get Started", accessibilityID: "hook-get-started", action: onGetStarted)
            TextLinkButton(title: "Explore Demo Collection", accessibilityID: "hook-explore-demo", action: onExploreDemo)
                .frame(maxWidth: .infinity)
        }
        .padding(Tokens.Space.lg)
    }
}
