import AuthenticationServices
import SwiftUI

/// Apple's own button. The name arrives only on the first authorization for an Apple account.
struct AppleSignInButton: View {
    var onSignIn: (AppleSignInPayload) -> Void
    var onFailure: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var currentNonce: String?

    var body: some View {
        SignInWithAppleButton(.signIn) { request in
            let nonce = AppleSignInNonce.random()
            currentNonce = nonce
            request.requestedScopes = [.fullName, .email]
            request.nonce = AppleSignInNonce.sha256(nonce)
        } onCompletion: { result in
            switch result {
            case .success(let authorization):
                guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
                    onFailure()
                    return
                }
                let idToken = credential.identityToken.flatMap { String(data: $0, encoding: .utf8) }
                let fullName = credential.fullName.flatMap(Self.displayName)
                onSignIn(AppleSignInPayload(idToken: idToken, nonce: currentNonce, fullName: fullName))
            case .failure(let error):
                // Closing the sheet is a choice, not an error.
                if (error as? ASAuthorizationError)?.code != .canceled { onFailure() }
            }
        }
        .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
        // The button keeps its first style until its identity changes.
        .id(colorScheme)
        .frame(height: AppTheme.TapTarget.button)
        .clipShape(Capsule())
        #if !SIGN_IN_WITH_APPLE_ENABLED
        .overlay {
            // Local fallback while Sign in with Apple entitlement is off (Personal Team).
            // Define SIGN_IN_WITH_APPLE_ENABLED and add the entitlement on a paid Apple Developer team.
            Button {
                Haptics.lightImpact()
                onSignIn(AppleSignInPayload(fullName: LaunchConfiguration.isUITestMode ? "Sam Lee" : nil))
            } label: {
                Color.white.opacity(0.001)
            }
            .accessibilityLabel("Sign in with Apple")
            .accessibilityIdentifier("hook-apple")
        }
        #else
        .accessibilityLabel("Sign in with Apple")
        .accessibilityIdentifier("hook-apple")
        #endif
    }

    static func displayName(_ components: PersonNameComponents) -> String? {
        let name = PersonNameComponentsFormatter.localizedString(from: components, style: .default)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }
}

/// Name and username on one screen. The username follows the name until the collector edits it.
struct NameView: View {
    let savedName: String?
    let savedUsername: String?
    let asksForName: Bool
    var isAvailable: (String) -> Bool
    var onSave: (_ name: String, _ username: String) -> Void

    @State private var name = ""
    @State private var username = ""
    @State private var isUsernameEdited = false
    @FocusState private var focus: Field?

    private enum Field { case name, username }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isTaken: Bool { !username.isEmpty && !isAvailable(username) }
    private var hasValidUsername: Bool { Username.length.contains(username.count) && !isTaken }
    private var canSave: Bool { !trimmedName.isEmpty && hasValidUsername }

    var body: some View {
        OnboardingStepPage(
            title: OnboardingCopy.nameTitle,
            subtitle: OnboardingCopy.nameSubtitle,
            titleID: "name-title"
        ) {
            VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                if asksForName {
                    field {
                        TextField("Name", text: $name)
                            .textContentType(.name)
                            .textInputAutocapitalization(.words)
                            .submitLabel(.next)
                            .focused($focus, equals: .name)
                            .onSubmit { focus = .username }
                            .accessibilityIdentifier("name-field")
                    }
                }
                field {
                    Text("@")
                        .foregroundStyle(username.isEmpty ? AppTheme.Color.textTertiary : AppTheme.Color.accent)
                        .accessibilityHidden(true)
                    TextField("username", text: usernameText)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.asciiCapable)
                        .submitLabel(.done)
                        .focused($focus, equals: .username)
                        .onSubmit(save)
                        .accessibilityLabel("Username")
                        .accessibilityIdentifier("username-field")
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(AppTheme.Color.accent)
                        .opacity(hasValidUsername ? 1 : 0)
                        .scaleEffect(hasValidUsername ? 1 : 0.9)
                        .animation(AppTheme.Motion.snappy, value: hasValidUsername)
                        .accessibilityHidden(true)
                }
                Text(OnboardingCopy.usernameNote(username, isTaken: isTaken))
                    .font(AppTheme.Typography.feedMeta)
                    .foregroundStyle(isTaken ? AppTheme.Color.negative : AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("username-note")
            }
        } footer: {
            PrimaryButton(
                title: OnboardingCopy.nameAction,
                accessibilityID: "name-save",
                isEnabled: canSave,
                action: save
            )
        }
        .onAppear {
            name = savedName ?? ""
            isUsernameEdited = savedUsername != nil
            username = savedUsername ?? Username.suggestion(for: name)
            focus = asksForName ? .name : .username
        }
        .onChange(of: name) { _, value in
            if value.count > 40 { name = String(value.prefix(40)) }
            if !isUsernameEdited { username = Username.suggestion(for: name) }
        }
        .onChange(of: hasValidUsername) { _, isValid in
            if isValid { Haptics.selection() }
        }
    }

    /// Only typing goes through here, so a suggested username never counts as an edit.
    private var usernameText: Binding<String> {
        Binding {
            username
        } set: { value in
            let cleaned = Username.cleaned(value)
            guard cleaned != username else { return }
            username = cleaned
            isUsernameEdited = !cleaned.isEmpty
        }
    }

    private func field<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 2) { content() }
            .font(AppTheme.Typography.title3)
            .foregroundStyle(AppTheme.Color.textPrimary)
            .autocorrectionDisabled()
            .padding(.horizontal, AppTheme.Space.md)
            .frame(minHeight: 60)
            .watchInputField(cornerRadius: AppTheme.Radius.md)
    }

    private func save() {
        guard canSave else { return }
        onSave(trimmedName, username)
    }
}
