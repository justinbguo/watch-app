import SwiftUI

/// Everything the scan can say besides an answer. The words live here so they keep one voice.
enum ScanPrompt: Equatable {
    case photo(PhotoProblem)
    case unknown
    case failure(ScanFailure)

    enum Action: Equatable {
        case retake
        case tryAgain
        case search
    }

    var title: String {
        switch self {
        case .photo(.glare): "Tilt slightly to cut glare"
        case .photo(.blur): "Hold steady for a sharper dial"
        case .unknown: "We can’t tell which watch this is"
        case .failure(.offline): "You’re offline"
        case .failure(.signedOut): "You’re signed out"
        case .failure(.dailyLimit): "You’ve used today’s scans"
        case .failure(.server): "The scan didn’t finish"
        case .failure(.notConnected): "Photo scans aren’t available yet"
        case .failure(.unreadablePhoto): "That photo didn’t open"
        }
    }

    var message: String {
        switch self {
        case .photo(.glare): "A bright spot covers part of the dial."
        case .photo(.blur): "The details look soft, so the answer may be wrong."
        case .unknown: "Try again closer and straight on, or find it by name."
        case .failure(.offline): "Scanning needs a connection. You can still add the watch by name."
        case .failure(.signedOut): "Scanning needs an account. Sign in from Settings, or add the watch by name."
        case .failure(.dailyLimit): "More open up within 24 hours. You can still add the watch by name."
        case .failure(.server): "Something went wrong on our side. Your photo is still here."
        case .failure(.notConnected): "This version can’t read photos. You can add the watch by name."
        case .failure(.unreadablePhoto): "Take a new one, or add the watch by name."
        }
    }

    var primary: Action {
        switch self {
        case .photo, .unknown, .failure(.unreadablePhoto): .retake
        case .failure(.offline), .failure(.signedOut), .failure(.server): .tryAgain
        case .failure(.dailyLimit), .failure(.notConnected): .search
        }
    }
}

/// The photo on the stage, what happened, and every way forward.
struct ScanPromptView: View {
    let prompt: ScanPrompt
    var photoData: Data?
    var onAction: (ScanPrompt.Action) -> Void
    var onUseAnyway: () -> Void
    var onManual: () -> Void

    var body: some View {
        OnboardingStagePage(stageMinimum: AppTheme.Layout.onboardingStageWatchMinimum, footerPadding: AppTheme.Space.md) {
            ScanStagePhoto(photoData: photoData)
        } sheet: {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                Text(prompt.title)
                    .font(AppTheme.Typography.stepTitle)
                    .tracking(AppTheme.Tracking.stepTitle)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("scan-prompt-title")
                Text(prompt.message)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        } footer: {
            VStack(spacing: AppTheme.Space.sm) {
                primaryButton
                if case .photo = prompt {
                    SecondaryButton(title: "Use it anyway", accessibilityID: "scan-prompt-use-anyway", action: onUseAnyway)
                } else {
                    if prompt.primary != .search {
                        SecondaryButton(
                            title: "Search by name",
                            systemImage: "magnifyingglass",
                            accessibilityID: "scan-prompt-search"
                        ) { onAction(.search) }
                    }
                    TextLinkButton(title: "Enter it by hand", accessibilityID: "scan-prompt-manual", action: onManual)
                }
            }
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "scan-prompt")
        }
    }

    @ViewBuilder
    private var primaryButton: some View {
        switch prompt.primary {
        case .retake:
            PrimaryButton(title: "Retake photo", systemImage: "camera", accessibilityID: "scan-prompt-retake") {
                onAction(.retake)
            }
        case .tryAgain:
            PrimaryButton(title: "Try again", accessibilityID: "scan-prompt-try-again") { onAction(.tryAgain) }
        case .search:
            PrimaryButton(title: "Search by name", systemImage: "magnifyingglass", accessibilityID: "scan-prompt-search") {
                onAction(.search)
            }
        }
    }
}

/// One to three likely watches. One tap answers.
struct ScanChooseView: View {
    let options: [CloseMatch]
    var photoData: Data?
    var onPick: (CloseMatch) -> Void
    var onNone: () -> Void

    var body: some View {
        OnboardingStagePage(stageMinimum: AppTheme.Layout.onboardingStageWatchMinimum, footerPadding: AppTheme.Space.md) {
            ScanStagePhoto(photoData: photoData)
        } sheet: {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                Text(options.count == 1 ? "Is this your watch?" : "Which one is it?")
                    .font(AppTheme.Typography.stepTitle)
                    .tracking(AppTheme.Tracking.stepTitle)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                CloseMatchList(options: options, onPick: onPick)
            }
        } footer: {
            SecondaryButton(
                title: options.count == 1 ? "It’s a different watch" : "None of these",
                accessibilityID: "scan-choose-none",
                action: onNone
            )
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "scan-choose")
        }
    }
}

struct CloseMatchList: View {
    let options: [CloseMatch]
    var selected: String? = nil
    var onPick: (CloseMatch) -> Void

    /// Versions of one model differ by reference. Otherwise the model name tells them apart.
    private var isOneModel: Bool { Set(options.map(\.modelID)).count == 1 }

    var body: some View {
        VStack(spacing: AppTheme.Space.xs) {
            ForEach(options) { option in
                Button {
                    Haptics.selection()
                    onPick(option)
                } label: {
                    row(option)
                }
                .buttonStyle(QuietButtonStyle())
                .accessibilityAddTraits(isSelected(option) ? .isSelected : [])
                .accessibilityIdentifier("scan-option-\(WatchArtworkAsset.normalizedSlug(option.id))")
            }
        }
    }

    private func isSelected(_ option: CloseMatch) -> Bool {
        option.reference != nil && option.reference == selected
    }

    private func row(_ option: CloseMatch) -> some View {
        HStack(spacing: AppTheme.Space.sm) {
            VStack(alignment: .leading, spacing: 2) {
                if isOneModel, let reference = option.reference {
                    Text(reference)
                        .font(AppTheme.Typography.mono(size: 16, weight: .medium))
                        .tracking(AppTheme.Tracking.numeric)
                } else {
                    Text(option.model).font(AppTheme.Typography.headline)
                }
                if !option.difference.isEmpty {
                    Text(option.difference)
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
            }
            .foregroundStyle(AppTheme.Color.textPrimary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: isSelected(option) ? "checkmark" : "chevron.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isSelected(option) ? AppTheme.Color.accent : AppTheme.Color.textTertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.sm)
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        .background(
            AppTheme.Color.canvas,
            in: RoundedRectangle(cornerRadius: AppTheme.Layout.trayFieldRadius, style: .continuous)
        )
        .contentShape(Rectangle())
    }
}

/// Picks the exact version. Every part of it is optional.
struct ReferenceTray: View {
    let options: [CloseMatch]
    let current: String
    var onPick: (String) -> Void
    var onDifferentWatch: () -> Void
    var onClose: () -> Void

    @State private var typed: String

    init(
        options: [CloseMatch],
        current: String,
        onPick: @escaping (String) -> Void,
        onDifferentWatch: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.options = options.filter { $0.reference != nil }
        self.current = current
        self.onPick = onPick
        self.onDifferentWatch = onDifferentWatch
        self.onClose = onClose
        _typed = State(initialValue: current)
    }

    var body: some View {
        EditTray(
            title: options.isEmpty ? "Reference" : "Close matches",
            saveTitle: "Save",
            titleID: "reference-title",
            closeID: "reference-close",
            saveID: "reference-save",
            onClose: onClose,
            onSave: { onPick(String(typed.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))) }
        ) {
            CloseMatchList(options: options, selected: current) { onPick($0.reference ?? "") }
            TrayField(
                title: "Reference, if you know it",
                text: $typed,
                usesMono: true,
                accessibilityID: "reference-field"
            )
            TextLinkButton(title: "It’s a different watch", accessibilityID: "reference-different", action: onDifferentWatch)
                .frame(maxWidth: .infinity)
        }
    }
}

private struct ScanStagePhoto: View {
    var photoData: Data?

    var body: some View {
        if let image = photoData.flatMap({ PhotoCache.image(from: $0) }) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: AppTheme.Layout.cameraReticle, height: AppTheme.Layout.cameraReticle)
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.Layout.cameraReticleRadius, style: .continuous))
                .shadow(color: .black.opacity(0.35), radius: 18, y: 12)
                .accessibilityLabel("Your photo")
        }
    }
}
