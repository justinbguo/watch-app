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
                            .tracking(AppTheme.Tracking.title)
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
                                selectionMode: question.mode,
                                symbolName: OnboardingOptionCatalog.symbolName(for: question.id, option: option),
                                styleIconName: OnboardingOptionCatalog.styleIconName(for: question.id, option: option),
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
    var selectionMode: OnboardingSelectionMode = .single
    var symbolName: String? = nil
    var styleIconName: String? = nil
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
                selectionIndicator
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.sm)
            .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.button, alignment: .leading)
            .background(isSelected ? AppTheme.Color.accentMuted : Color.clear)
            .tactileOption(isSelected: isSelected)
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityIdentifier(accessibilityID)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .animation(AppTheme.Motion.standard, value: isSelected)
    }

    @ViewBuilder
    private var optionIcon: some View {
        if let marketplace {
            BrandLogoView(assetName: marketplace.logoAssetName, height: 28)
                .frame(width: 72, alignment: .leading)
        } else if let styleIconName {
            StyleAIcon(name: styleIconName, size: 36)
        } else if let symbolName {
            Image(systemName: symbolName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(AppTheme.Color.accent)
                .frame(width: 29, height: 29)
                .accessibilityHidden(true)
        }
    }

    private var selectionIndicator: some View {
        ZStack {
            if selectionMode == .single {
                Circle()
                    .stroke(isSelected ? AppTheme.Color.accent : AppTheme.Color.textSecondary, lineWidth: 2)
                    .frame(width: 22, height: 22)
                Circle()
                    .fill(AppTheme.Color.accent)
                    .frame(width: 10, height: 10)
                    .opacity(isSelected ? 1 : 0)
            } else {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(isSelected ? AppTheme.Color.accent : AppTheme.Color.textSecondary, lineWidth: 2)
                    .frame(width: 22, height: 22)
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(AppTheme.Color.accent)
                    .frame(width: 22, height: 22)
                    .opacity(isSelected ? 1 : 0)
                Image(systemName: "checkmark")
                    .font(AppTheme.Typography.captionEmphasis)
                    .foregroundStyle(AppTheme.Color.buttonLabel)
                    .opacity(isSelected ? 1 : 0)
            }
        }
        .accessibilityHidden(true)
    }
}
