import SwiftUI

/// One tap picks the goal and moves on.
struct GoalView: View {
    let selected: CollectorGoal?
    var onSelect: (CollectorGoal) -> Void

    var body: some View {
        OnboardingStepPage(
            title: OnboardingCopy.goalTitle,
            subtitle: OnboardingCopy.goalSubtitle,
            titleID: "goal-title"
        ) {
            VStack(spacing: AppTheme.Space.sm) {
                ForEach(CollectorGoal.allCases) { goal in
                    row(goal)
                }
            }
        } footer: {
            EmptyView()
        }
    }

    private func row(_ goal: CollectorGoal) -> some View {
        let isSelected = selected == goal
        return Button {
            Haptics.selection()
            onSelect(goal)
        } label: {
            HStack(spacing: AppTheme.Space.sm) {
                StyleAIcon(name: goal.iconName, size: 40)
                Text(goal.rawValue)
                    .font(AppTheme.Typography.body)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.sm)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .background(isSelected ? AppTheme.Color.accentMuted : Color.clear)
            .tactileOption(isSelected: isSelected)
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("goal-\(goal)")
    }
}

/// Mirrors the answers back as a started collection with the next steps, then names the paywall.
struct PlanView: View {
    let sample: SampleWatchReference
    let answers: OnboardingAnswers
    var onContinue: () -> Void

    var body: some View {
        OnboardingStepPage(
            title: OnboardingCopy.planTitle(answers.watchIntent, name: answers.name),
            titleID: "plan-title"
        ) {
            VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                watchRow
                VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                    Text("Your first week")
                        .font(AppTheme.Typography.headline)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    SetupChecklistCard(checklist: checklist)
                }
            }
        } footer: {
            Text(OnboardingCopy.planNote)
                .font(AppTheme.Typography.feedMeta)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, AppTheme.Space.xs)
            PrimaryButton(title: OnboardingCopy.planAction, accessibilityID: "plan-continue", action: onContinue)
        }
    }

    private var watchRow: some View {
        HStack(spacing: AppTheme.Space.sm) {
            CatalogWatchArtwork(sample: sample, size: 88)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(sample.displayName)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(CurrencyMath.formatUSD(cents: sample.estimatedMarketValueCents))
                    .font(AppTheme.Typography.money)
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.hero)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let gain {
                    Text(PortfolioChartFormatting.deltaLine(
                        cents: gain,
                        tenthsOfPercent: CurrencyMath.gainLossTenthsOfPercent(
                            valueCents: sample.estimatedMarketValueCents,
                            costCents: answers.firstWatchCostCents ?? 0
                        )
                    ))
                    .font(AppTheme.Typography.mono(size: 14, weight: .medium))
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(gain >= 0 ? AppTheme.Color.positive : AppTheme.Color.negative)
                    .accessibilityIdentifier("plan-gain")
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var gain: Int? {
        answers.firstWatchCostCents.map {
            CurrencyMath.gainLossCents(valueCents: sample.estimatedMarketValueCents, costCents: $0)
        }
    }

    private var checklist: SetupChecklist {
        SetupChecklist.make(
            intent: answers.watchIntent,
            goal: answers.goal,
            firstWatchName: sample.model,
            progress: SetupChecklist.Progress(
                ownedCount: answers.watchIntent == .own ? 1 : 0,
                hasCost: answers.firstWatchCostCents != nil,
                savedCount: answers.watchIntent == .want ? 1 : 0
            )
        )
    }
}
