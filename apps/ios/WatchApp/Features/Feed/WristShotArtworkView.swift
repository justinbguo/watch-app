import SwiftUI
import UIKit

struct WristShotArtworkView: View {
    let style: WatchArtworkStyle
    var photoData: Data?
    var watchName: String? = nil
    var brand: String? = nil
    var model: String? = nil
    var reference: String? = nil
    var height: CGFloat = 220

    var body: some View {
        ZStack {
            if let photoData, let image = UIImage(data: photoData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                VStack(spacing: Tokens.Space.sm) {
                    WatchArtworkView(
                        style: style,
                        reference: reference,
                        brand: brand,
                        model: model,
                        watchName: watchName,
                        size: min(height * 0.62, 148),
                        presentation: .plain
                    )
                    Text("Wrist shot")
                        .font(Tokens.Typography.caption)
                        .foregroundStyle(Tokens.Color.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipped()
        .accessibilityHidden(true)
    }
}
