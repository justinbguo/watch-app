import PhotosUI
import SwiftUI

struct EditProfileSheet: View {
    private enum AvatarEdit {
        case unchanged
        case removed
        case picked(Data, UIImage)
    }

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss
    @State private var displayName = ""
    @State private var handle = ""
    @State private var bio = ""
    @State private var showsValue = true
    @State private var handleError: String?
    @State private var avatarEdit = AvatarEdit.unchanged
    @State private var avatarError: String?
    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        EditTray(
            title: "Edit Profile",
            saveTitle: "Save",
            titleID: "profile-edit-title",
            closeID: "profile-edit-close",
            saveID: "profile-save",
            onClose: close,
            onSave: save
        ) {
            avatar
            TrayField(title: "Name", text: $displayName, accessibilityID: "profile-edit-name")
            TrayField(title: "Handle", text: $handle, accessibilityID: "profile-edit-handle")
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .onChange(of: handle) { _, _ in handleError = nil }
            if let handleError {
                TrayError(message: handleError, accessibilityID: "profile-edit-handle-error")
            }
            TrayField(
                title: "Bio",
                text: $bio,
                lines: 2...4,
                characterLimit: AppTheme.Layout.profileBioCharacterLimit,
                accessibilityID: "profile-edit-bio"
            )
            TrayBox {
                Toggle(isOn: $showsValue) {
                    VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                        Text("Show collection value")
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                        Text("Other collectors see your total, never the price of a watch.")
                            .font(AppTheme.Typography.feedMeta)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(AppTheme.Color.accent)
                .accessibilityIdentifier("profile-edit-show-value")
            }
        }
        .onAppear {
            displayName = appState.profile.resolvedDisplayName
            handle = appState.profile.resolvedHandle
            bio = appState.profile.bio ?? ""
            showsValue = appState.profile.showCollectionValue
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { await loadPhoto(item) }
        }
    }

    private var shownImage: UIImage? {
        switch avatarEdit {
        case .unchanged: return appState.avatarImage(for: appState.profile.id)
        case .removed: return nil
        case .picked(_, let image): return image
        }
    }

    private var avatar: some View {
        VStack(spacing: AppTheme.Space.xs) {
            PhotosPicker(selection: $pickerItem, matching: .images) {
                VStack(spacing: AppTheme.Space.xs) {
                    CollectorAvatarImage(
                        name: displayName.isEmpty ? appState.profile.resolvedDisplayName : displayName,
                        image: shownImage,
                        size: AppTheme.Layout.editProfileAvatar
                    )
                    Text(shownImage == nil ? "Add photo" : "Change photo")
                        .font(AppTheme.Typography.hairlineGhost)
                        .foregroundStyle(AppTheme.Color.accent)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(QuietButtonStyle())
            .accessibilityLabel(shownImage == nil ? "Add photo" : "Change photo")
            .accessibilityIdentifier("profile-edit-photo")

            if shownImage != nil {
                Button("Remove photo") {
                    Haptics.lightImpact()
                    avatarError = nil
                    avatarEdit = .removed
                }
                .font(AppTheme.Typography.feedMeta)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .frame(minHeight: AppTheme.TapTarget.minimum)
                .buttonStyle(QuietButtonStyle())
                .accessibilityIdentifier("profile-edit-photo-remove")
            }
            if let avatarError {
                TrayError(message: avatarError, accessibilityID: "profile-edit-photo-error")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, AppTheme.Space.xs)
    }

    private func loadPhoto(_ item: PhotosPickerItem) async {
        let data = try? await item.loadTransferable(type: Data.self)
        // Cleared so the same photo can be picked again after a removal.
        pickerItem = nil
        guard let data, let jpeg = AvatarPhoto.jpeg(from: data), let image = UIImage(data: jpeg) else {
            avatarError = "That photo did not load. Try another one."
            return
        }
        avatarError = nil
        avatarEdit = .picked(jpeg, image)
    }

    private func save() {
        guard appState.isHandleAvailable(handle) else {
            handleError = "\(Profile.normalizedHandle(handle)) is taken. Try another handle."
            return
        }
        do {
            switch avatarEdit {
            case .unchanged: break
            case .removed: try appState.setAvatar(nil)
            case .picked(let jpeg, _): try appState.setAvatar(jpeg)
            }
        } catch {
            avatarError = "Could not save your photo. Try again."
            return
        }
        appState.updateProfile(displayName: displayName, handle: handle, bio: bio)
        if showsValue != appState.profile.showCollectionValue {
            appState.setShowsCollectionValue(showsValue)
        }
        close()
    }

    private func close() {
        WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
    }
}
