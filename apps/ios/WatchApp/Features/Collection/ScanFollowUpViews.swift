import PhotosUI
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
    var isCaseback = false
    var onAction: (ScanPrompt.Action) -> Void
    var onUseAnyway: () -> Void
    var onManual: () -> Void

    var body: some View {
        OnboardingStagePage(stageMinimum: AppTheme.Layout.onboardingStageWatchMinimum, footerPadding: AppTheme.Space.md) {
            ScanStagePhoto(photoData: photoData)
        } sheet: {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                Text(isCaseback && prompt == .photo(.blur) ? "Hold steady for clearer markings" : prompt.title)
                    .font(AppTheme.Typography.stepTitle)
                    .tracking(AppTheme.Tracking.stepTitle)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("scan-prompt-title")
                Text(isCaseback && prompt == .photo(.glare) ? "A bright spot covers part of the caseback." : prompt.message)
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
    let brand: String
    let traits: ScanTraits
    var photoData: Data?
    var onPick: (CloseMatch) -> Void
    var onHelp: (() -> Void)? = nil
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
                VStack(spacing: AppTheme.Space.xs) {
                    ForEach(options) { option in
                        Button {
                            Haptics.selection()
                            onPick(option)
                        } label: {
                            row(option)
                        }
                        .buttonStyle(QuietButtonStyle())
                        .accessibilityIdentifier("scan-option-\(WatchArtworkAsset.normalizedSlug(option.id))")
                    }
                }
            }
        } footer: {
            if let onHelp {
                PrimaryButton(title: "Help me decide", accessibilityID: "scan-choose-help", action: onHelp)
            }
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

    private func row(_ option: CloseMatch) -> some View {
        HStack(spacing: AppTheme.Space.sm) {
            picture(option)
                .frame(width: 52, height: 52)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(option.model).font(AppTheme.Typography.headline)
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
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppTheme.Color.textTertiary)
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

    /// Our own cutout when one matches the photo, or the maker's mark.
    @ViewBuilder
    private func picture(_ option: CloseMatch) -> some View {
        if let id = BundledLook.id(brand: brand, names: [option.model], traits: traits, reference: nil),
           let sample = WatchCatalog.reference(id: id) {
            CatalogWatchArtwork(sample: sample, size: 52)
        } else if let logo = WatchmakerBrand.logoAssetName(forWatchBrand: brand) {
            BrandLogoView(assetName: logo, size: 40)
        }
    }
}

/// Takes the exact version from a collector who knows it. Nobody has to.
struct ReferenceTray: View {
    var suggestions: [String] = []
    var onSave: (String, ReferenceSource) -> Void
    var onClose: () -> Void

    @State private var typed: String
    @State private var pickedPhoto: PhotosPickerItem?
    @State private var scannedRefs: [String] = []
    @State private var isReadingPhoto = false
    @State private var scanNote: String?
    @State private var ocrTask: Task<Void, Never>?

    init(
        current: String,
        suggestions: [String] = [],
        onSave: @escaping (String, ReferenceSource) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.suggestions = suggestions
        self.onSave = onSave
        self.onClose = onClose
        _typed = State(initialValue: current)
    }

    private func save() {
        let value = String(typed.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        let source: ReferenceSource = scannedRefs.contains { $0.caseInsensitiveCompare(value) == .orderedSame } ? .photo
            : suggestions.contains { $0.caseInsensitiveCompare(value) == .orderedSame } ? .suggested : .typed
        onSave(value, source)
    }

    private var chips: [String] {
        var seen: Set<String> = []
        return (scannedRefs + suggestions).filter { seen.insert($0.uppercased()).inserted }
    }

    var body: some View {
        EditTray(
            title: "Know the reference?",
            saveTitle: "Save",
            titleID: "reference-title",
            closeID: "reference-close",
            saveID: "reference-save",
            onClose: onClose,
            onSave: save
        ) {
            TrayField(title: "Reference", text: $typed, usesMono: true, accessibilityID: "reference-field")
            if !chips.isEmpty {
                VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                    Text(scannedRefs.isEmpty ? "Likely references" : "Found on photo & likely matches")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                    ScrollView(.horizontal) {
                        HStack(spacing: AppTheme.Space.xs) {
                            ForEach(chips, id: \.self) { ref in
                                Button {
                                    Haptics.selection()
                                    typed = ref
                                } label: {
                                    Text(ref)
                                        .font(AppTheme.Typography.mono(size: 13, weight: .medium))
                                        .foregroundStyle(AppTheme.Color.hairlineGhostLabel)
                                        .padding(.horizontal, AppTheme.Space.sm)
                                        .padding(.vertical, AppTheme.Space.xs)
                                }
                                .buttonStyle(HairlineGhostButtonStyle(shape: .capsule, expandsHitTarget: true))
                                .accessibilityIdentifier("reference-chip-\(ref)")
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
            }
            PhotosPicker(selection: $pickedPhoto, matching: .images) {
                HairlineGhostLabel(
                    content: .iconAndText(
                        icon: "text.viewfinder",
                        title: isReadingPhoto ? "Reading photo..." : "Read from caseback photo"
                    ),
                    size: .standard,
                    isLoading: isReadingPhoto
                )
                .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.button)
            }
            .buttonStyle(HairlineGhostButtonStyle())
            .disabled(isReadingPhoto)
            .accessibilityIdentifier("reference-scan-caseback")
            .onChange(of: pickedPhoto) { _, item in
                guard let item else { return }
                ocrTask?.cancel()
                isReadingPhoto = true
                scanNote = nil
                ocrTask = Task {
                    defer {
                        isReadingPhoto = false
                        pickedPhoto = nil
                        ocrTask = nil
                    }
                    guard let data = try? await item.loadTransferable(type: Data.self) else {
                        guard !Task.isCancelled else { return }
                        scanNote = "Could not open that photo."
                        return
                    }
                    let refs = await WatchPhotoPreparer.readReferences(in: data)
                    guard !Task.isCancelled else { return }
                    scannedRefs = refs
                    if let first = refs.first {
                        typed = first
                    } else {
                        scanNote = "No reference number found in that photo."
                    }
                }
            }
            .onDisappear { ocrTask?.cancel() }
            if let scanNote {
                Text(scanNote)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
            Text("It’s on your papers, between the lugs, or on the caseback. The number on the movement is a different one.")
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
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

/// One question about the watch in hand. One tap answers, and nobody has to know.
struct ScanQuestionCard: View {
    /// `nil` while the photo is being read again. The marks around the lens show that it is working.
    let question: ScanQuestion?
    var onAnswer: (String) -> Void
    var onType: () -> Void
    var onPhotoOfBack: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: AppTheme.Space.md) {
            Group {
                if let question { ScanStepTitle(question.text) } else { ProgressView("Taking another look") }
            }
            .accessibilityIdentifier("scan-question-title")
            if let question {
                VStack(spacing: AppTheme.Space.xs) {
                    ForEach(Array(question.options.enumerated()), id: \.element) { index, option in
                        row(option, id: "scan-answer-\(index)") { onAnswer(option) }
                    }
                    if question.asksForBack {
                        row("Take a photo of it", systemImage: "camera", id: "scan-answer-back-photo", action: onPhotoOfBack)
                    }
                    HStack(spacing: AppTheme.Space.xs) {
                        row("Type it", systemImage: "keyboard", id: "scan-answer-type", isPaired: true, action: onType)
                        row("Not sure", id: "scan-answer-unsure", isQuiet: true, isPaired: true) { onAnswer("") }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .transition(.opacity)
            }
        }
        .animation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion), value: question)
    }

    private func row(
        _ title: String, systemImage: String? = nil, id: String, isQuiet: Bool = false, isPaired: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            HStack(spacing: AppTheme.Space.xs) {
                if let systemImage { Image(systemName: systemImage).accessibilityHidden(true) }
                Text(title)
            }
                .font(AppTheme.Typography.headline)
                .foregroundStyle(isQuiet ? AppTheme.Color.textSecondary : AppTheme.Color.textPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, AppTheme.Space.md)
                .padding(.vertical, AppTheme.Space.sm)
                .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.button, maxHeight: isPaired ? .infinity : nil, alignment: .leading)
                .background(
                    AppTheme.Color.surfaceSecondary,
                    in: RoundedRectangle(cornerRadius: AppTheme.Layout.trayFieldRadius, style: .continuous)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(QuietButtonStyle())
        .accessibilityIdentifier(id)
    }
}

/// The owner's own words, for when no option fits.
struct ScanTypedAnswerTray: View {
    let question: ScanQuestion
    var onSend: (String) -> Void
    var onClose: () -> Void

    @State private var typed = ""

    var body: some View {
        EditTray(
            title: question.asksForBack ? "Copy what it says" : "Your own answer",
            saveTitle: "Send",
            titleID: "scan-typed-title",
            closeID: "scan-typed-close",
            saveID: "scan-typed-send",
            onClose: onClose,
            onSave: send
        ) {
            TrayField(
                title: question.text, text: $typed, lines: 1...4,
                characterLimit: ScanQuestionAnswer.maxLength, startsFocused: true, accessibilityID: "scan-typed-field"
            )
            if question.asksForBack {
                Text("Names, codes, and numbers all help. A model number helps most.")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func send() {
        let answer = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        // Nothing typed is not an answer, so the question stays.
        if answer.isEmpty { onClose() } else { onSend(String(answer.prefix(ScanQuestionAnswer.maxLength))) }
    }
}

/// Camera for the back of the watch. The photo library is one tap away.
struct ScanBackCamera: View {
    var onPhoto: (Data) -> Void
    var onClose: () -> Void

    @State private var isTorchOn = false
    @State private var isWatchInFrame = false
    @State private var showsLibrary = false
    @State private var picked: PhotosPickerItem?

    var body: some View {
        ZStack {
            WristShotCameraPreview(
                torchOn: isTorchOn,
                deniedMessage: "Choose a photo from your library, or go back and type what it says.",
                watchInFrame: $isWatchInFrame,
                onPhoto: onPhoto
            )
            .ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    CloseIconButton(accessibilityID: "scan-back-close", action: onClose)
                }
                .padding(.horizontal, AppTheme.Space.md)
                WristShotCameraHUD(
                    title: "Back of the watch",
                    titleAccessibilityID: "scan-back-title",
                    idPrefix: "scan-back",
                    torchOn: $isTorchOn,
                    simulatorImageName: "watch-rolex-datejust-126334",
                    caption: "Get close enough to read it",
                    shutterLabel: "Take photo of the back",
                    onLibrary: { showsLibrary = true },
                    watchInFrame: isWatchInFrame,
                    onSimulatorPhoto: { if let data = $0 { onPhoto(data) } }
                )
            }
        }
        .environment(\.colorScheme, .dark)
        .photosPicker(isPresented: $showsLibrary, selection: $picked, matching: .images)
        .task(id: picked) {
            guard let picked, let data = try? await picked.loadTransferable(type: Data.self), !Task.isCancelled else { return }
            onPhoto(data)
        }
    }
}

private struct ScanStepTitle: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(AppTheme.Typography.stepTitle)
            .tracking(AppTheme.Tracking.stepTitle)
            .foregroundStyle(AppTheme.Color.textPrimary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}
