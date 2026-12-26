import SwiftUI

struct BirthdayView: View {
    let saved: Birthday?
    var onSave: (Birthday) -> Void

    @State private var date = Birthday(year: 1990, month: 1, day: 1).date() ?? Date()
    /// Stays off until the wheel moves, so nobody submits the starting date by accident.
    @State private var hasPicked = false

    var body: some View {
        OnboardingStepPage(
            title: OnboardingCopy.birthdayTitle,
            subtitle: OnboardingCopy.birthdaySubtitle,
            titleID: "birthday-title"
        ) {
            DatePicker("Birthday", selection: $date, in: Birthday.allowed(), displayedComponents: .date)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .environment(\.calendar, .gregorian)
                .frame(maxWidth: .infinity)
                .padding(.vertical, AppTheme.Space.sm)
                .watchInputField(cornerRadius: AppTheme.Radius.lg)
        } footer: {
            PrimaryButton(
                title: OnboardingCopy.birthdayAction,
                accessibilityID: "birthday-save",
                isEnabled: hasPicked
            ) {
                onSave(Birthday(date))
            }
        }
        .onAppear {
            guard let saved, let savedDate = saved.date() else { return }
            date = savedDate
            hasPicked = true
        }
        .onChange(of: date) { hasPicked = true }
    }
}

/// Rolls the year back from today, then lands on a watch from the birth year.
struct BirthYearView: View {
    let year: Int
    let fact: BirthYearFact
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shownYear: Int
    @State private var hasLanded = false

    init(year: Int, fact: BirthYearFact, onContinue: @escaping () -> Void) {
        self.year = year
        self.fact = fact
        self.onContinue = onContinue
        _shownYear = State(initialValue: Calendar.gregorian.component(.year, from: Date()))
    }

    var body: some View {
        OnboardingStagePage {
            VStack(spacing: -AppTheme.Space.md) {
                VStack(spacing: 0) {
                    Text("The year you were born")
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.WatchStage.ink.opacity(0.8))
                        .accessibilityIdentifier("birth-year-context")
                    Text(String(shownYear))
                        .font(AppTheme.Typography.mono(size: 96, weight: .bold))
                        .tracking(-6)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(AppTheme.WatchStage.ink)
                        .accessibilityLabel(String(year))
                        .accessibilityIdentifier("birth-year")
                }
                Image(fact.imageName)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 216)
                    .shadow(color: .black.opacity(0.5), radius: 20, y: 12)
                    .scaleEffect(hasLanded || reduceMotion ? 1 : 0.95)
                    .offset(y: hasLanded || reduceMotion ? 0 : 24)
                    .opacity(hasLanded ? 1 : 0)
                    .accessibilityLabel(fact.imageDescription)
            }
            .padding(.vertical, AppTheme.Space.md)
            .frame(maxHeight: .infinity)
        } sheet: {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                Text(fact.headline)
                    .font(AppTheme.Typography.stepTitle)
                    .tracking(AppTheme.Tracking.stepTitle)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("birth-year-title")
                Text(fact.title)
                    .font(AppTheme.Typography.headline)
                    .foregroundStyle(AppTheme.Color.accent)
                Text(fact.text)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .opacity(hasLanded ? 1 : 0)
        } footer: {
            PrimaryButton(title: "Continue", accessibilityID: "birth-year-continue", action: onContinue)
        }
        .task { await rewind() }
    }

    /// Slows down as it nears the year, with a tick for each step.
    private func rewind() async {
        let start = shownYear
        if !reduceMotion, !LaunchConfiguration.isUITestMode, start > year {
            let steps = min(start - year, 24)
            for step in 1...steps {
                let progress = Double(step) / Double(steps)
                shownYear = start - Int((Double(start - year) * progress).rounded())
                Haptics.tick(0.2 + 0.5 * progress)
                try? await Task.sleep(for: .milliseconds(28 + Int(90 * progress * progress)))
                if Task.isCancelled { return }
            }
            Haptics.heavyImpact()
        }
        shownYear = year
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion)) { hasLanded = true }
    }
}
