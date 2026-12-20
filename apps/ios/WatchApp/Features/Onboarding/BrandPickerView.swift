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

                    LazyVGrid(columns: columns, spacing: AppTheme.Space.sm) {
                        ForEach(WatchmakerBrand.allCases) { brand in
                            brandTile(brand)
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

    private func brandTile(_ brand: WatchmakerBrand) -> some View {
        let isSelected = selected.contains(brand.displayName)
        return Button {
            Haptics.selection()
            onSelect(brand.displayName)
        } label: {
            VStack(spacing: AppTheme.Space.sm) {
                BrandLogoView(assetName: brand.logoAssetName, height: 36)
                    .padding(.horizontal, AppTheme.Space.xs)
                Text(brand.displayName)
                    .font(AppTheme.Typography.captionEmphasis)
                    .tracking(AppTheme.Tracking.tight)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: 32)
            }
            .padding(AppTheme.Space.sm)
            .frame(maxWidth: .infinity, minHeight: 108, maxHeight: 108)
            .background(isSelected ? AppTheme.Color.accentMuted : Color.clear)
            .tactileOption(isSelected: isSelected)
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityIdentifier("brand-\(brand.displayName)")
        .accessibilityLabel(brand.displayName)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}
