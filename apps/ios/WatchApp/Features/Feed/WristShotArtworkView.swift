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
            RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous)
                .fill(Tokens.Color.background)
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
                        size: min(height * 0.62, 148)
                    )
                    Text("Wrist shot")
                        .font(Tokens.Typography.overline)
                        .foregroundStyle(Tokens.Color.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous)
                .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
        )
        .accessibilityHidden(true)
    }
}
