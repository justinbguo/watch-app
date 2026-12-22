import SwiftUI

struct ReportPostSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss
    let post: FeedPost

    @State private var reason = ContentReport.postReasons[0]
    @State private var submitted = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            HStack {
                Text(submitted ? "Report received" : "Report Post")
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                Spacer(minLength: 0)
                CloseIconButton(accessibilityID: "feed-report-close") { close() }
            }

            if submitted {
                Text("Thanks for flagging this take. We recorded the report on this device.")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("feed-report-confirmation")
                PrimaryButton(title: "Done", accessibilityID: "feed-report-done") {
                    close()
                }
            } else {
                Text("Choose a reason. The report stays in your local store for review.")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                ForEach(ContentReport.postReasons, id: \.self) { option in
                    Button {
                        Haptics.selection()
                        reason = option
                    } label: {
                        HStack {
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
            try appState.reportPost(postID: post.id, reason: reason)
            submitted = true
        } catch {
            errorMessage = "Could not record that report."
        }
    }

    private func close() {
        WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
    }
}
