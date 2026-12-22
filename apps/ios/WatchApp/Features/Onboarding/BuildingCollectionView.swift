import SwiftUI
import UIKit

struct BuildingCollectionView: View {
    let stepIndex: Int
    var sample: SampleWatchReference? = nil
    var photoData: Data? = nil

    private let steps = [
        "Reading the dial and case",
        "Matching the reference",
        "Checking recent market values",
        "Building your collection"
    ]

    var body: some View {
        VStack(spacing: AppTheme.Space.lg) {
            Spacer(minLength: AppTheme.Space.md)

            artwork
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("building-watch")

            VStack(spacing: AppTheme.Space.xs) {
                Text(currentStepTitle)
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)
                    .accessibilityIdentifier("building-title")
                Text("Hang tight. TimeBox is matching this watch and lining up a sample value.")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, AppTheme.Space.lg)

            progressDots

            Spacer(minLength: AppTheme.Space.lg)
        }
        .padding(.horizontal, AppTheme.Space.md)
        .animation(AppTheme.Motion.reveal, value: stepIndex)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("building-collection")
    }

    @ViewBuilder
    private var artwork: some View {
        if let photoData, let image = UIImage(data: photoData) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: AppTheme.Layout.buildingWatchArtwork, height: AppTheme.Layout.buildingWatchArtwork)
        } else if let sample {
            WatchArtworkView(sample: sample, size: AppTheme.Layout.buildingWatchArtwork, presentation: .plain)
        } else {
            WatchArtworkView(
                style: .generic,
                size: AppTheme.Layout.buildingWatchArtwork,
                presentation: .plain
            )
        }
    }

    private var currentStepTitle: String {
        let index = min(max(stepIndex, 0), steps.count - 1)
        return steps[index]
    }

    private var progressDots: some View {
        HStack(spacing: AppTheme.Space.xs) {
            ForEach(steps.indices, id: \.self) { index in
                Capsule()
                    .fill(index <= stepIndex ? AppTheme.Color.accent : AppTheme.Color.surfaceSecondary)
                    .frame(width: index == stepIndex ? 22 : 8, height: 8)
            }
        }
        .accessibilityIdentifier("building-progress")
    }
}
