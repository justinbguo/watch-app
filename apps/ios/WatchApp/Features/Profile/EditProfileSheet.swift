import SwiftUI

struct EditProfileSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss
    @State private var displayName = ""
    @State private var handle = ""
    @State private var bio = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Tokens.Space.md) {
                LabeledField(title: "Display name", text: $displayName, accessibilityID: "profile-edit-name")
                LabeledField(title: "Handle", text: $handle, accessibilityID: "profile-edit-handle")
                VStack(alignment: .leading, spacing: Tokens.Space.xxs) {
                    Text("Bio")
                        .font(Tokens.Typography.caption)
                        .foregroundStyle(Tokens.Color.textSecondary)
                    TextEditor(text: $bio)
                        .font(Tokens.Typography.body)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 96)
                        .padding(Tokens.Space.xs)
                        .watchInputField()
                        .accessibilityIdentifier("profile-edit-bio")
                }
                PrimaryButton(title: "Save profile", accessibilityID: "profile-save") {
                    appState.updateProfile(displayName: displayName, handle: handle, bio: bio)
                    close()
                }
            }
            .padding(Tokens.Space.lg)
            .watchScreenBackground()
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CloseIconButton(accessibilityID: "profile-edit-close") { close() }
                }
            }
            .onAppear {
                displayName = appState.profile.resolvedDisplayName
                handle = appState.profile.resolvedHandle
                bio = appState.profile.bio ?? ""
            }
        }
    }

    private func close() {
        WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
    }
}
