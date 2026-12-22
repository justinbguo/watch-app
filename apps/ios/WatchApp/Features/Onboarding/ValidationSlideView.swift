import SwiftUI

struct ValidationSlideView: View {
    let content: OnboardingValidationContent
    var onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            OnboardingStepHeader(
                title: content.title,
                subtitle: content.body,
                titleID: "validation-title"
            )
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.top, AppTheme.Space.lg)

            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                    WatchHeroCard(sampleID: content.sampleID, size: 120)

                    VStack(spacing: 0) {
                        ForEach(Array(content.cards.enumerated()), id: \.element.id) { index, card in
                            VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                                Text(card.title)
                                    .font(AppTheme.Typography.headline)
                                    .foregroundStyle(AppTheme.Color.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(card.detail)
                                    .font(AppTheme.Typography.callout)
                                    .foregroundStyle(AppTheme.Color.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.vertical, AppTheme.Space.sm)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            if index < content.cards.count - 1 {
                                HairlineDivider()
                            }
                        }
                    }
                }
                .padding(.horizontal, AppTheme.Space.lg)
                .padding(.bottom, AppTheme.Space.md)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingContinueFooter {
                PrimaryButton(
                    title: "Continue",
                    accessibilityID: "validation-continue",
                    action: onContinue
                )
            }
        }
    }
}
