import SwiftUI
import UIKit

struct WristShotArtworkView: View {
    var photoData: Data?
    /// Shown when the post has no photo.
    let artwork: WatchArtworkView
    var height: CGFloat = AppTheme.Layout.feedPostArtworkHeight

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .fill(AppTheme.Color.surface)

            RadialGradient(
                colors: [
                    AppTheme.Color.accentMuted.opacity(0.55),
                    AppTheme.Color.surface.opacity(0.2),
                    Color.clear
                ],
                center: .center,
                startRadius: 12,
                endRadius: height * 0.62
            )

            if let photoData, let image = PhotoCache.image(from: photoData) {
                // The overlay keeps a wide photo from stretching the card.
                Color.clear.overlay {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
            } else {
                fittedArtwork
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var fittedArtwork: WatchArtworkView {
        var fitted = artwork
        fitted.size = min(height * 0.82, AppTheme.Layout.feedPostWatchArtwork)
        fitted.presentation = .plain
        return fitted
    }
}
