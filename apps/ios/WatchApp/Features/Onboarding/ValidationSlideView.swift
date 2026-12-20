import SwiftUI

struct ValidationSlideView: View {
    let content: OnboardingValidationContent
    var onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                    WatchHeroCard(sampleID: content.sampleID, size: 120)

                    VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                        Text(content.title)
                            .font(AppTheme.Typography.title)
                            .tracking(AppTheme.Tracking.headline)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("validation-title")
                        Text(content.body)
                            .font(AppTheme.Typography.body)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(spacing: AppTheme.Space.sm) {
                        ForEach(content.cards) { card in
                            Card {
                                VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                                    Text(card.title)
                                        .font(AppTheme.Typography.headline)
                                        .foregroundStyle(AppTheme.Color.textPrimary)
                                    Text(card.detail)
                                        .font(AppTheme.Typography.callout)
                                        .foregroundStyle(AppTheme.Color.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }
            }

            PrimaryButton(
                title: "Continue",
                accessibilityID: "validation-continue",
                action: onContinue
            )
        }
        .padding(AppTheme.Space.lg)
    }
}
