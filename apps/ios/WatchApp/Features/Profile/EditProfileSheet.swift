import SwiftUI

struct EditProfileSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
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
                        .frame(minHeight: 96)
                        .padding(Tokens.Space.xs)
                        .overlay(
                            RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                                .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
                        )
                        .accessibilityIdentifier("profile-edit-bio")
                }
                PrimaryButton(title: "Save profile", accessibilityID: "profile-save") {
                    appState.updateProfile(displayName: displayName, handle: handle, bio: bio)
                    dismiss()
                }
                Spacer()
            }
            .padding(Tokens.Space.lg)
            .watchScreenBackground()
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onAppear {
                displayName = appState.profile.resolvedDisplayName
                handle = appState.profile.resolvedHandle
                bio = appState.profile.bio ?? ""
            }
        }
    }
}
