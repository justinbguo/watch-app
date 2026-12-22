import SwiftUI

struct SocialProofView: View {
    var onContinue: () -> Void

    private let reviews: [CollectorReview] = [
        CollectorReview(
            handle: "Night diver",
            quote: "I finally stopped guessing what the Sub was worth. The 30-day move sat next to the reference, and I knew whether to wait."
        ),
        CollectorReview(
            handle: "Strap swapper",
            quote: "Box and papers used to live in three drawers. Now the Santos card shows both, plus what I paid at the AD."
        ),
        CollectorReview(
            handle: "Grail hunter",
            quote: "I scanned a friend's Speedmaster for fun. Seeing the comps land in a few seconds is what sold me on logging my own pieces."
        )
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            OnboardingStepHeader(
                title: "Collectors keep the whole box in one place",
                titleID: "social-proof-title",
                alignment: .center,
                textAlignment: .center
            )
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.top, AppTheme.Space.lg)

            ScrollView {
                VStack(spacing: AppTheme.Space.lg) {
                    ratingBadge
                    avatarStack

                    VStack(spacing: AppTheme.Space.sm) {
                        ForEach(reviews) { review in
                            reviewCard(review)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, AppTheme.Space.lg)
                .padding(.bottom, AppTheme.Space.md)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingContinueFooter {
                PrimaryButton(title: "Continue", accessibilityID: "social-proof-continue", action: onContinue)
            }
        }
    }

    private var ratingBadge: some View {
        HStack(spacing: AppTheme.Space.sm) {
            Image(systemName: "laurel.leading")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(AppTheme.Color.accent)
            VStack(spacing: 2) {
                Text("4.7 ★")
                    .font(AppTheme.Typography.mono(size: 28, weight: .bold))
                    .tracking(AppTheme.Tracking.hero)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityIdentifier("social-proof-rating")
                Text("Collector rating")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
            Image(systemName: "laurel.trailing")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(AppTheme.Color.accent)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, AppTheme.Space.sm)
    }

    private var avatarStack: some View {
        HStack(spacing: -12) {
            ForEach(Array(["ND", "SS", "GH", "WC"].enumerated()), id: \.offset) { index, initials in
                Text(initials)
                    .font(AppTheme.Typography.captionEmphasis)
                    .foregroundStyle(AppTheme.Color.buttonLabel)
                    .frame(width: 40, height: 40)
                    .background(index.isMultiple(of: 2) ? AppTheme.Color.buttonFill : AppTheme.Color.accent)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(AppTheme.Color.canvas, lineWidth: 2))
            }
        }
        .accessibilityHidden(true)
    }

    private func reviewCard(_ review: CollectorReview) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            HStack {
                Text(review.handle)
                    .font(AppTheme.Typography.headline)
                    .tracking(AppTheme.Tracking.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
                Spacer()
                Text("★★★★★")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.accent)
                    .accessibilityLabel("5 stars")
            }
            Text(review.quote)
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(AppTheme.Space.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tactileCard()
    }
}

private struct CollectorReview: Identifiable {
    var handle: String
    var quote: String
    var id: String { handle }
}
