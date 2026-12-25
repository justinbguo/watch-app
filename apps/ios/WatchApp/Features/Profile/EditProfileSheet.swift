import SwiftUI

struct EditProfileSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss
    @State private var displayName = ""
    @State private var handle = ""
    @State private var bio = ""
    @State private var handleError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            HStack(alignment: .center, spacing: AppTheme.Space.sm) {
                Text("Edit Profile")
                    .font(AppTheme.Typography.title3)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("profile-edit-title")
                Spacer(minLength: 0)
                CloseIconButton(accessibilityID: "profile-edit-close") { close() }
            }

            LabeledField(title: "Display name", text: $displayName, accessibilityID: "profile-edit-name")
            LabeledField(title: "Handle", text: $handle, accessibilityID: "profile-edit-handle")
                .onChange(of: handle) { _, _ in handleError = nil }
            if let handleError {
                Text(handleError)
                    .font(AppTheme.Typography.feedMeta)
                    .foregroundStyle(AppTheme.Color.negative)
                    .accessibilityIdentifier("profile-edit-handle-error")
            }

            VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                HStack {
                    Text("Bio")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                    Spacer(minLength: 0)
                    Text("\(bio.count)/\(AppTheme.Layout.profileBioCharacterLimit)")
                        .font(AppTheme.Typography.mono(size: 12, weight: .medium))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textTertiary)
                        .accessibilityIdentifier("profile-edit-bio-count")
                }
                TextEditor(text: $bio)
                    .font(AppTheme.Typography.body)
                    .scrollContentBackground(.hidden)
                    .scrollIndicators(.hidden)
                    .frame(minHeight: 72, maxHeight: 88)
                    .padding(AppTheme.Space.xs)
                    .watchInputField()
                    .accessibilityIdentifier("profile-edit-bio")
                    .onChange(of: bio) { _, newValue in
                        if newValue.count > AppTheme.Layout.profileBioCharacterLimit {
                            bio = String(newValue.prefix(AppTheme.Layout.profileBioCharacterLimit))
                        }
                    }
            }

            PrimaryButton(title: "Save profile", accessibilityID: "profile-save") {
                guard appState.isHandleAvailable(handle) else {
                    handleError = "\(Profile.normalizedHandle(handle)) is taken. Try another handle."
                    return
                }
                appState.updateProfile(displayName: displayName, handle: handle, bio: bio)
                close()
            }
        }
        .onAppear {
            displayName = appState.profile.resolvedDisplayName
            handle = appState.profile.resolvedHandle
            bio = appState.profile.bio ?? ""
        }
    }

    private func close() {
        WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
    }
}
