import SwiftUI

struct BrandPickerView: View {
    let question: OnboardingQuestion
    let selected: Set<String>
    var onSelect: (String) -> Void
    var onContinue: () -> Void

    private let columns = [
        GridItem(.flexible(), spacing: AppTheme.Space.sm),
        GridItem(.flexible(), spacing: AppTheme.Space.sm)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            OnboardingStepHeader(
                title: question.title,
                subtitle: question.subtitle,
                titleID: "question-title"
            )
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.top, AppTheme.Space.lg)

            ScrollView {
                LazyVGrid(columns: columns, spacing: AppTheme.Space.sm) {
                    ForEach(WatchmakerBrand.allCases) { brand in
                        brandTile(brand)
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
                    accessibilityID: "question-continue",
                    isEnabled: !selected.isEmpty,
                    action: onContinue
                )
            }
        }
    }

    private func brandTile(_ brand: WatchmakerBrand) -> some View {
        let isSelected = selected.contains(brand.displayName)
        return Button {
            Haptics.selection()
            onSelect(brand.displayName)
        } label: {
            VStack(spacing: AppTheme.Space.xs) {
                BrandLogoView(assetName: brand.logoAssetName, size: AppTheme.Layout.brandPickerLogo)
                Text(brand.displayName)
                    .font(AppTheme.Typography.brandTileName)
                    .tracking(AppTheme.Tracking.tight)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, AppTheme.Space.xs)
            .padding(.vertical, AppTheme.Space.sm)
            .frame(maxWidth: .infinity, minHeight: AppTheme.Layout.brandPickerCardHeight, maxHeight: AppTheme.Layout.brandPickerCardHeight)
            .background(isSelected ? AppTheme.Color.accentMuted : Color.clear)
            .tactileOption(isSelected: isSelected)
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityIdentifier("brand-\(brand.displayName)")
        .accessibilityLabel(brand.displayName)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}
