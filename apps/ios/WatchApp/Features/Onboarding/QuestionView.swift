import SwiftUI

struct QuestionView: View {
    let question: OnboardingQuestion
    let selected: Set<String>
    var onSelect: (String) -> Void
    var onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                    VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                        Text(question.title)
                            .font(AppTheme.Typography.title)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("question-title")
                        Text(question.subtitle)
                            .font(AppTheme.Typography.body)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(spacing: AppTheme.Space.sm) {
                        ForEach(question.options, id: \.self) { option in
                            OptionCard(
                                title: option,
                                isSelected: selected.contains(option),
                                symbolName: OnboardingOptionCatalog.symbolName(for: question.id, option: option),
                                marketplace: OnboardingOptionCatalog.marketplace(for: option),
                                accessibilityID: "\(question.optionAccessibilityPrefix)-\(option)"
                            ) {
                                onSelect(option)
                            }
                        }
                    }
                }
            }

            PrimaryButton(
                title: "Continue",
                accessibilityID: "question-continue",
                isEnabled: !selected.isEmpty,
                action: onContinue
            )
        }
        .padding(AppTheme.Space.lg)
    }
}

struct OptionCard: View {
    let title: String
    let isSelected: Bool
    var symbolName: String? = nil
    var marketplace: MarketplaceBrand? = nil
    var accessibilityID: String
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            HStack(spacing: AppTheme.Space.sm) {
                optionIcon
                Text(title)
                    .font(AppTheme.Typography.body)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: AppTheme.Space.sm)
                checkmarkBadge
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.sm)
            .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.button, alignment: .leading)
            .background(isSelected ? AppTheme.Color.accentMuted : AppTheme.Color.surface)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    .stroke(
                        isSelected ? AppTheme.Color.accent : AppTheme.Color.stroke,
                        lineWidth: isSelected ? 2 : AppTheme.Stroke.hairline
                    )
            )
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityIdentifier(accessibilityID)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .animation(AppTheme.Motion.standard, value: isSelected)
    }

    @ViewBuilder
    private var optionIcon: some View {
        if let marketplace {
            MarketplaceBrandMark(brand: marketplace, size: 29)
        } else if let symbolName {
            Image(systemName: symbolName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(AppTheme.Color.accent)
                .frame(width: 29, height: 29)
                .accessibilityHidden(true)
        }
    }

    private var checkmarkBadge: some View {
        ZStack {
            Circle()
                .fill(isSelected ? AppTheme.Color.accent : AppTheme.Color.surfaceSecondary)
                .frame(width: 24, height: 24)
            Image(systemName: "checkmark")
                .font(AppTheme.Typography.captionEmphasis)
                .foregroundStyle(isSelected ? AppTheme.Color.buttonLabel : Color.clear)
                .scaleEffect(isSelected ? 1 : 0.4)
                .opacity(isSelected ? 1 : 0)
        }
        .accessibilityHidden(true)
    }
}
