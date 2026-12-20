import SwiftUI

/// Watchmaker or marketplace logo from `Assets.xcassets`.
/// Light and Dark appearances resolve automatically from the imageset.
/// Marks are square 512 pt assets, so the view stays square and uses
/// `scaledToFit` with no clipping. Rounded app icons keep their own corners.
struct BrandLogoView: View {
    let assetName: String
    var size: CGFloat = 32

    var body: some View {
        Image(assetName)
            .renderingMode(.original)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
