import SwiftUI
import UIKit

/// Renders `CollectionShareCardView` to a `@3x` PNG for the system share sheet.
/// Editor chrome and the close `X` stay off the exported poster.
@MainActor
enum CollectionShareRenderer {
    static let scale: CGFloat = 3

    static func render(
        _ snapshot: CollectionShareSnapshot,
        colorScheme: ColorScheme = .light
    ) -> UIImage? {
        let card = CollectionShareCardView(snapshot: snapshot)
            .environment(\.colorScheme, colorScheme)
        let renderer = ImageRenderer(content: card)
        renderer.scale = scale
        renderer.proposedSize = ProposedViewSize(
            width: AppTheme.Layout.collectionShareCardWidth,
            height: AppTheme.Layout.collectionSharePosterHeight
        )
        return renderer.uiImage
    }

    static func pngData(
        _ snapshot: CollectionShareSnapshot,
        colorScheme: ColorScheme = .light
    ) -> Data? {
        render(snapshot, colorScheme: colorScheme)?.pngData()
    }
}
