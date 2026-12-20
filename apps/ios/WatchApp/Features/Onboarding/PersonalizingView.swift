import SwiftUI

struct PersonalizingView: View {
    let stages: [OnboardingPersonalizingStage]
    var onFinished: () -> Void

    @State private var completedCount = 0

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
            Spacer()
            WatchHeroCard(sampleID: SampleWatchCatalog.cartierSantos.id, size: 120)
            Text("Personalizing your experience")
                .font(AppTheme.Typography.display)
                .tracking(AppTheme.Tracking.headline)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("personalizing-title")

            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                ForEach(Array(stages.enumerated()), id: \.offset) { index, stage in
                    HStack(spacing: AppTheme.Space.sm) {
                        ZStack {
                            Circle()
                                .stroke(AppTheme.Color.stroke, lineWidth: AppTheme.Stroke.hairline)
                                .frame(width: 22, height: 22)
                            if index < completedCount {
                                Circle()
                                    .fill(AppTheme.Color.accent)
                                    .frame(width: 22, height: 22)
                                Image(systemName: "checkmark")
                                    .font(AppTheme.Typography.captionEmphasis)
                                    .foregroundStyle(AppTheme.Color.buttonLabel)
                            }
                        }
                        Text(stage.title)
                            .font(AppTheme.Typography.body)
                            .foregroundStyle(index < completedCount ? AppTheme.Color.textPrimary : AppTheme.Color.textSecondary)
                    }
                    .opacity(index <= completedCount ? 1 : 0.55)
                }
            }
            Spacer()
        }
        .padding(AppTheme.Space.lg)
        .task {
            await animateStages()
        }
    }

    private func animateStages() async {
        completedCount = 0
        let delay: UInt64 = LaunchConfiguration.isUITestMode ? 40_000_000 : 280_000_000
        for index in stages.indices {
            try? await Task.sleep(nanoseconds: delay)
            await MainActor.run {
                withAnimation(AppTheme.Motion.standard) {
                    completedCount = index + 1
                }
                Haptics.lightImpact()
            }
        }
        try? await Task.sleep(nanoseconds: LaunchConfiguration.isUITestMode ? 40_000_000 : 220_000_000)
        await MainActor.run {
            Haptics.success()
            onFinished()
        }
    }
}
