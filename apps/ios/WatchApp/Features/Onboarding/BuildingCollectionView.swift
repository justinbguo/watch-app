import SwiftUI

struct BuildingCollectionView: View {
    let stepIndex: Int

    private let steps = [
        "Reading the dial and case",
        "Matching the reference",
        "Checking recent market values",
        "Building your collection"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.lg) {
            Spacer()
            Text("Building your collection…")
                .font(Tokens.Typography.display)
                .tracking(Tokens.Tracking.headline)
                .foregroundStyle(Tokens.Color.textPrimary)
                .accessibilityIdentifier("building-title")
            VStack(alignment: .leading, spacing: Tokens.Space.md) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, title in
                    HStack(spacing: Tokens.Space.sm) {
                        Circle()
                            .fill(index <= stepIndex ? Tokens.Color.accent : Tokens.Color.stroke)
                            .frame(width: 8, height: 8)
                        Text(title)
                            .font(Tokens.Typography.body)
                            .foregroundStyle(index <= stepIndex ? Tokens.Color.textPrimary : Tokens.Color.textSecondary)
                    }
                    .opacity(index <= stepIndex ? 1 : 0.55)
                }
            }
            Spacer()
        }
        .padding(Tokens.Space.lg)
        .animation(Tokens.Motion.editorial, value: stepIndex)
    }
}
