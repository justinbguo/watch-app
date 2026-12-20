import SwiftUI

/// Watchmaker or marketplace logo from `Assets.xcassets`.
/// Light and Dark appearances resolve automatically from the imageset.
struct BrandLogoView: View {
    let assetName: String
    var height: CGFloat = 28

    var body: some View {
        Image(assetName)
            .renderingMode(.original)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .accessibilityHidden(true)
    }
}
