import SwiftUI

/// One tap picks the maker and moves on.
struct BrandPickerView: View {
    let selected: String?
    var onSelect: (WatchmakerBrand) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var columns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: AppTheme.Space.sm),
            count: dynamicTypeSize.isAccessibilitySize ? 1 : 2
        )
    }

    var body: some View {
        OnboardingStepPage(title: OnboardingCopy.brandTitle, titleID: "brand-title") {
            LazyVGrid(columns: columns, spacing: AppTheme.Space.sm) {
                ForEach(WatchmakerBrand.withCatalogWatches) { brand in
                    tile(brand)
                }
            }
        } footer: {
            EmptyView()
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

/// How the maker is doing, over a fan of its watches. Tap or swipe to bring the next one forward.
struct BrandInsightView: View {
    let brand: WatchmakerBrand
    var onContinue: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var front = 0

    private var insight: BrandInsight { BrandInsight.of(brand) }
    private var watches: [SampleWatchReference] { brand.renderedWatches }

    var body: some View {
        OnboardingStagePage {
            VStack(spacing: AppTheme.Space.sm) {
                WatchFan(watches: watches, front: $front)
                    .frame(maxHeight: AppTheme.Layout.onboardingStageWatch)
                    .accessibilityLabel("\(brand.displayName) watches")
                Text(WatchCatalog.lineName(for: watches[front]))
                    .font(AppTheme.Typography.watchRowTitle)
                    .foregroundStyle(AppTheme.WatchStage.ink)
                    .contentTransition(.opacity)
            }
        } sheet: {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                OnboardingSheetHeader(
                    title: OnboardingCopy.brandHeadline(WatchCatalog.catalogBrandName(for: brand), tenths: insight.oneYearTenths),
                    subtitle: OnboardingCopy.brandNote,
                    titleID: "brand-insight-title"
                )
                stats
            }
        } footer: {
            PrimaryButton(title: "Continue", accessibilityID: "brand-insight-continue", action: onContinue)
        }
    }

    private var stats: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppTheme.Space.sm))
            : AnyLayout(HStackLayout(alignment: .top, spacing: AppTheme.Space.sm))
        return layout {
            stat("1 year", CurrencyMath.formatPercent(tenthsOfPercent: insight.oneYearTenths), tenths: insight.oneYearTenths)
            stat("5 years", CurrencyMath.formatPercent(tenthsOfPercent: insight.fiveYearTenths), tenths: insight.fiveYearTenths)
            stat("Average price", CurrencyMath.formatUSD(cents: brand.averagePriceCents), tenths: nil)
        }
        .background(alignment: .topLeading) { AccessibilityStageMarker(identifier: "brand-insight-stats") }
    }

    private func stat(_ title: String, _ value: String, tenths: Int?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(AppTheme.Typography.mono(size: 19, weight: .bold))
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(
                    tenths.map { $0 < 0 ? AppTheme.Color.negative : AppTheme.Color.positive } ?? AppTheme.Color.textPrimary
                )
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.Color.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
