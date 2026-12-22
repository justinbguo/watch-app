import SwiftUI

/// Add Watch identifying stage. Shares the onboarding shimmer, steps, and pacing.
struct BuildingCollectionView: View {
    var sample: SampleWatchReference? = nil
    var photoData: Data? = nil
    var onFinished: (() -> Void)? = nil

    var body: some View {
        WatchScanIdentifyingView(
            sample: sample,
            photoData: photoData,
            titleAccessibilityID: "building-title",
            continueAccessibilityID: "building-continue",
            containerAccessibilityID: "building-collection",
            onFinished: { onFinished?() }
        )
        .padding(.top, AppTheme.Space.xl)
    }
}
