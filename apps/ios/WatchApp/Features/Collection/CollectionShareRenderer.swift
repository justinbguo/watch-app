import SwiftUI
import UIKit

/// Renders the 9:16 Story Poster to a `@3x` PNG for the system share sheet.
@MainActor
enum CollectionShareRenderer {
    static let scale: CGFloat = 3
    static let exportSize = CGSize(
        width: AppTheme.Layout.collectionShareCardWidth,
        height: AppTheme.Layout.collectionSharePosterHeight
    )

    static func render(
        _ snapshot: CollectionShareSnapshot,
        colorScheme: ColorScheme = .light
    ) -> UIImage? {
        let card = SharePosterCard(snapshot: snapshot, canvasSize: exportSize)
            .environment(\.colorScheme, colorScheme)
        let renderer = ImageRenderer(content: card)
        renderer.scale = scale
        renderer.proposedSize = ProposedViewSize(
            width: exportSize.width,
            height: exportSize.height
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
