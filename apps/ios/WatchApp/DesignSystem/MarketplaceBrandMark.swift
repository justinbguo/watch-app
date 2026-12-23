import SwiftUI

/// Marketplace marks for onboarding buy-location rows.
/// Uses the bundled logo imageset, including the Dark appearance variant.
struct MarketplaceBrandMark: View {
    let brand: MarketplaceBrand
    var size: CGFloat = 29

    var body: some View {
        BrandLogoView(assetName: brand.logoAssetName, size: size)
            .accessibilityHidden(true)
    }
}

struct GoogleGMark: View {
    var size: CGFloat = 22

    var body: some View {
        Text("G")
            .font(AppTheme.Typography.inter(size: size * 0.82, weight: .bold, relativeTo: .body))
            .foregroundStyle(
                LinearGradient(
                    colors: [
                        Color(red: 0.26, green: 0.52, blue: 0.96),
                        Color(red: 0.20, green: 0.66, blue: 0.33),
                        Color(red: 0.98, green: 0.74, blue: 0.02),
                        Color(red: 0.92, green: 0.26, blue: 0.21)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
