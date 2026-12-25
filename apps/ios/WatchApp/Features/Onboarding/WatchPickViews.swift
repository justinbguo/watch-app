import SwiftUI

/// One tap picks the maker and moves on.
struct BrandPickerView: View {
    let intent: WatchIntent
    let selected: String?
    var onSelect: (WatchmakerBrand) -> Void
    var onSwitchIntent: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var columns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: AppTheme.Space.sm),
            count: dynamicTypeSize.isAccessibilitySize ? 1 : 2
        )
    }

    var body: some View {
        OnboardingStepPage(title: OnboardingCopy.brandTitle(intent), titleID: "brand-title") {
            LazyVGrid(columns: columns, spacing: AppTheme.Space.sm) {
                ForEach(WatchmakerBrand.withCatalogWatches) { brand in
                    tile(brand)
                }
            }
        } footer: {
            TextLinkButton(
                title: OnboardingCopy.intentSwitch(intent),
                accessibilityID: "brand-switch-intent",
                action: onSwitchIntent
            )
        }
    }

    private func tile(_ brand: WatchmakerBrand) -> some View {
        let isSelected = selected == brand.displayName
        return Button {
            Haptics.selection()
            onSelect(brand)
        } label: {
            VStack(spacing: AppTheme.Space.xs) {
                BrandLogoView(assetName: brand.logoAssetName, size: AppTheme.Layout.brandPickerLogo)
                Text(brand.displayName)
                    .font(AppTheme.Typography.brandTileName)
                    .tracking(AppTheme.Tracking.tight)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(.horizontal, AppTheme.Space.xs)
            .padding(.vertical, AppTheme.Space.sm)
            .frame(maxWidth: .infinity, minHeight: AppTheme.Layout.brandPickerCardHeight)
            .background(isSelected ? AppTheme.Color.accentMuted : Color.clear)
            .tactileOption(isSelected: isSelected)
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityLabel(brand.displayName)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("brand-\(brand.displayName)")
    }
}

/// One tap picks the reference and shows its value.
struct WatchPickView: View {
    let brand: WatchmakerBrand
    let intent: WatchIntent
    let selectedID: String?
    var onSelect: (SampleWatchReference) -> Void
    var onNotListed: () -> Void

    @State private var showsNotListedNote = false

    var body: some View {
        OnboardingStepPage(
            title: OnboardingCopy.pickTitle(intent, brand: brand.displayName),
            subtitle: showsNotListedNote ? OnboardingCopy.notListedNote : nil,
            titleID: "pick-title"
        ) {
            VStack(spacing: AppTheme.Space.sm) {
                ForEach(brand.catalogWatches) { sample in
                    row(sample)
                }
            }
        } footer: {
            if intent == .own {
                TextLinkButton(title: OnboardingCopy.notListed, accessibilityID: "pick-not-listed") {
                    showsNotListedNote = true
                    onNotListed()
                }
            }
        }
    }

    private func row(_ sample: SampleWatchReference) -> some View {
        let isSelected = selectedID == sample.id
        return Button {
            Haptics.selection()
            onSelect(sample)
        } label: {
            HStack(spacing: AppTheme.Space.sm) {
                CatalogWatchArtwork(sample: sample, size: AppTheme.Layout.onboardingPickArtwork)
                VStack(alignment: .leading, spacing: 2) {
                    Text(sample.model)
                        .font(AppTheme.Typography.headline)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                    Text("\(sample.referenceNumber) · \(sample.caseSize)")
                        .font(AppTheme.Typography.mono(size: 13, weight: .medium))
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, AppTheme.Space.sm)
            .padding(.vertical, AppTheme.Space.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? AppTheme.Color.accentMuted : Color.clear)
            .tactileOption(isSelected: isSelected)
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("pick-\(sample.id)")
    }
}
