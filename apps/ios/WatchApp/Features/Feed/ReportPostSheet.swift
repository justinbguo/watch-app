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
        NavigationStack {
            VStack(alignment: .leading, spacing: Tokens.Space.md) {
                if submitted {
                    Text("Report received")
                        .font(Tokens.Typography.title)
                        .tracking(Tokens.Tracking.title)
                        .foregroundStyle(Tokens.Color.textPrimary)
                        .accessibilityIdentifier("feed-report-confirmation")
                    Text("Thanks for flagging this take. We recorded the report on this device.")
                        .font(Tokens.Typography.body)
                        .foregroundStyle(Tokens.Color.textSecondary)
                    PrimaryButton(title: "Done", accessibilityID: "feed-report-done") {
                        close()
                    }
                } else {
                    Text("Report Post")
                        .font(Tokens.Typography.title)
                        .tracking(Tokens.Tracking.title)
                    Text("Choose a reason. The report stays in your local store for review.")
                        .font(Tokens.Typography.body)
                        .foregroundStyle(Tokens.Color.textSecondary)

                    ForEach(ContentReport.postReasons, id: \.self) { option in
                        Button {
                            Haptics.selection()
                            reason = option
                        } label: {
                            HStack {
                                Text(option)
                                    .font(Tokens.Typography.body)
                                    .foregroundStyle(Tokens.Color.textPrimary)
                                Spacer()
                                if reason == option {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Tokens.Color.textPrimary)
                                }
                            }
                            .frame(minHeight: Tokens.TapTarget.minimum)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("feed-report-reason-\(option)")
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(Tokens.Typography.callout)
                            .foregroundStyle(Tokens.Color.negative)
                    }

                    PrimaryButton(title: "Submit report", accessibilityID: "feed-report-submit") {
                        submit()
                    }
                }
                Spacer()
            }
            .padding(Tokens.Space.lg)
            .watchScreenBackground()
            .navigationTitle("Report")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CloseIconButton(accessibilityID: "feed-report-close") { close() }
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
