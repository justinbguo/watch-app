import SwiftUI

struct ReportContentSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss
    let target: ReportTarget

    @State private var reason: String
    @State private var submitted = false
    @State private var errorMessage: String?

    init(target: ReportTarget) {
        self.target = target
        _reason = State(initialValue: target.reasons[0])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            HStack {
                Text(submitted ? "Report received" : target.title)
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                Spacer(minLength: 0)
                CloseIconButton(accessibilityID: "feed-report-close") { close() }
            }

            if submitted {
                Text("Thanks for flagging this. We recorded the report on this device.")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("feed-report-confirmation")
                PrimaryButton(title: "Done", accessibilityID: "feed-report-done") {
                    close()
                }
            } else {
                Text("Choose a reason. Our team reviews every report.")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                ForEach(target.reasons, id: \.self) { option in
                    Button {
                        Haptics.selection()
                        reason = option
                    } label: {
                        HStack(spacing: AppTheme.Space.sm) {
                            Image(systemName: ContentReport.reasonSymbol(option))
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(AppTheme.Color.textPrimary)
                                .frame(width: 28, height: 28)
                                .accessibilityHidden(true)
                            Text(option)
                                .font(AppTheme.Typography.body)
                                .foregroundStyle(AppTheme.Color.textPrimary)
                            Spacer()
                            if reason == option {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(AppTheme.Color.textPrimary)
                            }
                        }
                        .frame(minHeight: AppTheme.TapTarget.minimum)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("feed-report-reason-\(option)")
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.negative)
                }

                PrimaryButton(title: "Submit report", accessibilityID: "feed-report-submit") {
                    submit()
                }
            }
        }
    }

    private func submit() {
        do {
            try appState.reportContent(target, reason: reason)
            submitted = true
        } catch {
            errorMessage = "Could not record that report."
        }
    }

    private func close() {
        WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
    }
}
