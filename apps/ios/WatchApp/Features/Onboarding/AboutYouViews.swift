import AuthenticationServices
import SwiftUI

/// Apple's own button. The name arrives only on the first authorization for an Apple account.
struct AppleSignInButton: View {
    /// `nil` when Apple does not share a name.
    var onSignIn: (String?) -> Void
    var onFailure: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        SignInWithAppleButton(.signIn) { request in
            request.requestedScopes = [.fullName]
        } onCompletion: { result in
            switch result {
            case .success(let authorization):
                let credential = authorization.credential as? ASAuthorizationAppleIDCredential
                onSignIn(credential?.fullName.flatMap(Self.displayName))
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
        .overlay {
            // Local fallback while Sign in with Apple entitlement is off (Personal Team).
            // Re-enable the system sheet once a paid Apple Developer team is configured.
            Button {
                Haptics.lightImpact()
                onSignIn(LaunchConfiguration.isUITestMode ? "Sam Lee" : nil)
            } label: {
                Color.white.opacity(0.001)
            }
            .accessibilityLabel("Sign in with Apple")
            .accessibilityIdentifier("hook-apple")
        }
    }

    static func displayName(_ components: PersonNameComponents) -> String? {
        let name = PersonNameComponentsFormatter.localizedString(from: components, style: .default)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }
}

struct NameView: View {
    let savedName: String?
    var onSave: (String) -> Void
    var onSkip: () -> Void

    @State private var text = ""
    @FocusState private var isFocused: Bool

    private var name: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        OnboardingStepPage(
            title: OnboardingCopy.nameTitle,
            subtitle: OnboardingCopy.nameSubtitle,
            titleID: "name-title"
        ) {
            TextField("Name", text: $text)
                .font(AppTheme.Typography.title3)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .textContentType(.name)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($isFocused)
                .onSubmit(save)
                .onChange(of: text) { _, value in
                    if value.count > 40 { text = String(value.prefix(40)) }
                }
                .padding(.horizontal, AppTheme.Space.md)
                .frame(minHeight: 64)
                .watchInputField(cornerRadius: AppTheme.Radius.md)
                .accessibilityIdentifier("name-field")
        } footer: {
            PrimaryButton(
                title: OnboardingCopy.nameAction,
                accessibilityID: "name-save",
                isEnabled: !name.isEmpty,
                action: save
            )
            TextLinkButton(title: OnboardingCopy.skip, accessibilityID: "name-skip", action: onSkip)
        }
        .onAppear {
            text = savedName ?? ""
            isFocused = true
        }
    }

    private func save() {
        guard !name.isEmpty else { return }
        onSave(name)
    }
}

/// One tap picks a range and moves on. A range is enough, so no birth date is stored.
struct AgeView: View {
    let selected: AgeRange?
    var onSelect: (AgeRange) -> Void
    var onSkip: () -> Void

    var body: some View {
        OnboardingStepPage(
            title: OnboardingCopy.ageTitle,
            subtitle: OnboardingCopy.ageSubtitle,
            titleID: "age-title"
        ) {
            VStack(spacing: AppTheme.Space.xs) {
                ForEach(AgeRange.allCases) { range in
                    row(range)
                }
            }
        } footer: {
            TextLinkButton(title: OnboardingCopy.ageSkip, accessibilityID: "age-skip", action: onSkip)
        }
    }

    private func row(_ range: AgeRange) -> some View {
        let isSelected = selected == range
        return Button {
            Haptics.selection()
            onSelect(range)
        } label: {
            Text(range.title)
                .font(AppTheme.Typography.body)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .padding(.horizontal, AppTheme.Space.md)
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .background(isSelected ? AppTheme.Color.accentMuted : Color.clear)
                .tactileOption(isSelected: isSelected)
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("age-\(range.rawValue)")
    }
}
