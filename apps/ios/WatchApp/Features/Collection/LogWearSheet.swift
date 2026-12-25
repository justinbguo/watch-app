import PhotosUI
import SwiftUI
import UIKit

/// Full-screen 3-slide flow for logging today's wear:
/// 1. Select the watch
/// 2. Live camera wrist shot with dial reticle (or choose from library / skip)
/// 3. Preview the captured photo, add a description, and optionally post to Feed
struct LogWearSheet: View {
    enum Step: Int, CaseIterable {
        case watch
        case photo
        case description
    }

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let watches: [Watch]

    @State private var step: Step = .watch
    @State private var isMovingForward = true
    @State private var selectedWatchID: UUID?
    @State private var showPhotoPicker = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var prefilledPhotoData: Data?
    @State private var torchOn = false
    @State private var note = ""
    @State private var prefilledNote = ""
    @State private var postsToFeed = false
    @State private var errorMessage: String?
    @FocusState private var isNoteFocused: Bool

    private let watchColumns = [
        GridItem(.flexible(), spacing: AppTheme.Space.sm),
        GridItem(.flexible(), spacing: AppTheme.Space.sm)
    ]

    init(watches: [Watch]) {
        self.watches = watches
        _selectedWatchID = State(initialValue: watches.count == 1 ? watches.first?.id : nil)
    }

    private var isCameraSlide: Bool {
        step == .photo
    }

    var body: some View {
        ZStack {
            (isCameraSlide ? Color.black : AppTheme.Color.canvas)
                .ignoresSafeArea()

            if isCameraSlide {
                cameraBackground
                    .ignoresSafeArea()
            }

            VStack(spacing: 0) {
                topBar

                ZStack {
                    switch step {
                    case .watch:
                        watchSlide
                            .transition(slideTransition)
                    case .photo:
                        photoHUDSlide
                            .transition(slideTransition)
                    case .description:
                        descriptionSlide
                            .transition(slideTransition)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !isCameraSlide {
                bottomDock
            }
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $pickerItem, matching: .images)
        .onAppear(perform: loadTodaysWear)
        .onChange(of: selectedWatchID) { _, _ in loadTodaysWear() }
        .onChange(of: step) { _, newStep in
            if newStep != .photo { torchOn = false }
        }
        .onChange(of: pickerItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    await MainActor.run {
                        photoData = data
                        Haptics.selection()
                        if step == .photo {
                            advance()
                        }
                    }
                }
            }
        }
    }

    private var slideTransition: AnyTransition {
        if reduceMotion {
            return .opacity
        }
        let insertionEdge: Edge = isMovingForward ? .trailing : .leading
        let removalEdge: Edge = isMovingForward ? .leading : .trailing
        return .asymmetric(
            insertion: .move(edge: insertionEdge).combined(with: .opacity),
            removal: .move(edge: removalEdge).combined(with: .opacity)
        )
    }

    private var topBar: some View {
        let iconColor: Color = isCameraSlide ? .white : AppTheme.Color.textPrimary
        let activeBar: Color = isCameraSlide ? .white : AppTheme.Color.accent
        let inactiveBar: Color = isCameraSlide ? Color.white.opacity(0.28) : AppTheme.Color.surfaceSecondary

        return HStack(spacing: AppTheme.Space.sm) {
            if step != .watch {
                Button(action: goBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(iconColor)
                        .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactileButtonStyle())
                .accessibilityLabel("Back")
                .accessibilityIdentifier("log-wear-back")
            } else {
                Color.clear
                    .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                    .accessibilityHidden(true)
            }

            HStack(spacing: 6) {
                ForEach(Step.allCases, id: \.self) { segment in
                    Capsule()
                        .fill(segment.rawValue <= step.rawValue ? activeBar : inactiveBar)
                        .frame(height: 3)
                }
            }
            .animation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion), value: step)
            .accessibilityHidden(true)

            CloseIconButton(
                accessibilityID: "log-wear-close",
                foreground: iconColor,
                action: close
            )
        }
        .padding(.horizontal, AppTheme.Space.sm)
        .padding(.top, AppTheme.Space.xs)
        .padding(.bottom, AppTheme.Space.xs)
    }

    // MARK: - Slide 1: Select Watch

    private var watchSlide: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                AccessibilityStageMarker(identifier: "log-wear-stage-watch")

                Text("Which watch are you wearing?")
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("log-wear-title")

                LazyVGrid(columns: watchColumns, spacing: AppTheme.Space.md) {
                    ForEach(watches) { watch in
                        let wornToday = appState.wearToday(for: watch.id) != nil
                        SelectableWatchCard(
                            title: WatchNameFormatting.displayModel(brand: watch.brand, model: watch.model),
                            subtitle: wornToday ? "Worn today" : (watch.brand ?? ""),
                            highlightsSubtitle: wornToday,
                            isSelected: selectedWatchID == watch.id,
                            accessibilityLabel: wornToday ? "\(watch.displayName), worn today" : watch.displayName,
                            accessibilityID: "log-wear-watch-\(watch.brand ?? "watch")",
                            action: { selectedWatchID = watch.id }
                        ) {
                            WatchArtworkView(
                                watch: watch,
                                size: AppTheme.Layout.collectionTwoColumnArtwork,
                                presentation: .studio
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.sm)
            .padding(.bottom, AppTheme.Space.lg)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Slide 2: Live Camera with Dial Frame

    private var cameraBackground: some View {
        WristShotCameraPreview(
            torchOn: torchOn,
            deniedMessage: "Choose a photo from your library or skip for now."
        ) { data in
            photoData = data
            advance()
        }
    }

    private var photoHUDSlide: some View {
        VStack(spacing: 0) {
            AccessibilityStageMarker(identifier: "log-wear-stage-photo")
            WristShotCameraHUD(
                title: selectedWatch?.displayName,
                titleAccessibilityID: "log-wear-title",
                idPrefix: "log-wear",
                torchOn: $torchOn,
                simulatorImageName: selectedWatch.flatMap { ComposeSubject.owned($0).bundledImageName },
                trailingTitle: photoData == nil ? "Skip" : "Keep",
                onTrailing: advance,
                onLibrary: { showPhotoPicker = true },
                onSimulatorPhoto: { data in
                    photoData = data
                    advance()
                }
            )
        }
    }

    // MARK: - Slide 3: Photo Preview + Description & Feed Opt-In

    private var descriptionSlide: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                AccessibilityStageMarker(identifier: "log-wear-stage-description")

                Text("Add a description")
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("log-wear-title")

                if let photoData, let uiImage = UIImage(data: photoData) {
                    capturedPhotoPreview(uiImage)
                } else if let selectedWatch {
                    selectedWatchSummary(selectedWatch)
                }

                noteField
                feedOptIn

                if let errorMessage {
                    Text(errorMessage)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.negative)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.sm)
            .padding(.bottom, AppTheme.Space.lg)
        }
        .scrollIndicators(.hidden)
    }

    private func capturedPhotoPreview(_ uiImage: UIImage) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 210)
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
                .accessibilityLabel("Captured wrist shot")
                .accessibilityIdentifier("log-wear-photo-preview")

            if let selectedWatch {
                HStack {
                    Text(selectedWatch.displayName)
                        .font(AppTheme.Typography.captionEmphasis)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                    Spacer()
                    Button {
                        Haptics.selection()
                        goBack()
                    } label: {
                        Text("Retake")
                            .font(AppTheme.Typography.captionEmphasis)
                            .foregroundStyle(AppTheme.Color.accent)
                    }
                    .buttonStyle(SoftEnamelTextButtonStyle())
                    .accessibilityIdentifier("log-wear-retake")
                }
                .padding(.horizontal, AppTheme.Space.xxs)
            }
        }
    }

    private func selectedWatchSummary(_ watch: Watch) -> some View {
        HStack(spacing: AppTheme.Space.sm) {
            WatchArtworkView(watch: watch, size: 48, presentation: .plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(watch.displayName)
                    .font(AppTheme.Typography.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
                Text(isUpdatingToday ? "Updating today's wear" : "Logging for today")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(AppTheme.Space.sm)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .fill(AppTheme.Color.surface)
        )
    }

    private var noteField: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
            Text("Description")
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.Color.textSecondary)
            TextField("Optional", text: $note, axis: .vertical)
                .font(AppTheme.Typography.body)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(3...6)
                .focused($isNoteFocused)
                .accessibilityLabel("Description, optional")
                .accessibilityIdentifier("log-wear-note")
                .padding(AppTheme.Space.sm)
                .watchInputField()
                .contentShape(Rectangle())
                .onTapGesture { isNoteFocused = true }
        }
    }

    private var feedOptIn: some View {
        Button {
            Haptics.selection()
            postsToFeed.toggle()
        } label: {
            HStack(spacing: AppTheme.Space.sm) {
                CheckboxMark(isChecked: postsToFeed || isPosted)
                VStack(alignment: .leading, spacing: 2) {
                    Text(isPosted ? "Posted to Feed" : "Post to Feed")
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                    if isPosted {
                        Text("Your post updates with these changes.")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                    } else if !appState.isFeedUnlocked {
                        Text("Invite 3 friends to unlock the full Feed.")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: AppTheme.TapTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(SoftEnamelTextButtonStyle())
        .disabled(isPosted)
        .animation(AppTheme.Motion.quick, value: postsToFeed)
        .accessibilityIdentifier("log-wear-post")
        .accessibilityValue(postsToFeed || isPosted ? "Checked" : "Not checked")
    }

    // MARK: - Bottom CTA Dock (Flat Matte Pill — No Enamel)

    private var bottomDock: some View {
        VStack(spacing: 0) {
            switch step {
            case .watch:
                FlatMattePrimaryButton(
                    title: "Continue",
                    accessibilityID: "log-wear-next",
                    isEnabled: selectedWatch != nil,
                    action: advance
                )
            case .photo:
                EmptyView()
            case .description:
                FlatMattePrimaryButton(
                    title: isUpdatingToday ? "Update today's wear" : "Log Wear",
                    accessibilityID: "log-wear-save",
                    isEnabled: selectedWatch != nil,
                    action: save
                )
            }
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.top, AppTheme.Space.sm)
        .padding(.bottom, AppTheme.Space.md)
        .background(AppTheme.Color.canvas.ignoresSafeArea(edges: .bottom))
    }

    // MARK: - Camera & Navigation

    private var selectedWatch: Watch? {
        watches.first { $0.id == selectedWatchID }
    }

    private var isUpdatingToday: Bool {
        selectedWatchID.flatMap(appState.wearToday(for:)) != nil
    }

    private var isPosted: Bool {
        appState.isPostedToFeed(selectedWatchID.flatMap(appState.wearToday(for:)))
    }

    private func advance() {
        isNoteFocused = false
        Haptics.selection()
        isMovingForward = true
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.morph, reduceMotion: reduceMotion)) {
            switch step {
            case .watch:
                step = .photo
            case .photo:
                step = .description
            case .description:
                break
            }
        }
    }

    private func goBack() {
        isNoteFocused = false
        Haptics.selection()
        isMovingForward = false
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.morph, reduceMotion: reduceMotion)) {
            switch step {
            case .watch:
                break
            case .photo:
                step = .watch
            case .description:
                step = .photo
            }
        }
    }

    /// Starts from today's saved note and photo. Anything the collector typed or
    /// shot in this session survives a change of watch.
    private func loadTodaysWear() {
        let entry = selectedWatchID.flatMap(appState.wearToday(for:))
        if note == prefilledNote {
            prefilledNote = entry?.note ?? ""
            note = prefilledNote
        }
        if photoData == prefilledPhotoData {
            prefilledPhotoData = entry?.photoPath.flatMap { appState.photoData(for: $0) }
            photoData = prefilledPhotoData
        }
    }

    private func save() {
        guard let selectedWatch else { return }
        do {
            try appState.logWearToday(
                watch: selectedWatch,
                note: note,
                photoData: photoData == prefilledPhotoData ? nil : photoData,
                postsToFeed: postsToFeed || isPosted
            )
            Haptics.success()
            close()
        } catch LocalStoreError.watchNotFound {
            errorMessage = "That watch is no longer in your collection. Pick another one."
        } catch {
            errorMessage = "Your wear is logged, but the Feed post did not go through. Try again."
        }
    }

    private func close() {
        WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
    }
}

/// Flat matte pill CTA (no enamel bevel, no specular gradient, no drop shadow).
private struct FlatMattePrimaryButton: View {
    let title: String
    let accessibilityID: String
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.lightImpact()
            action()
        } label: {
            Text(title)
                .font(AppTheme.Typography.headline)
                .tracking(AppTheme.Tracking.tight)
                .foregroundStyle(AppTheme.Color.buttonLabel)
                .frame(maxWidth: .infinity)
                .frame(height: AppTheme.TapTarget.button)
                .background(
                    Capsule(style: .continuous)
                        .fill(AppTheme.Color.accent)
                )
        }
        .buttonStyle(TactileButtonStyle(pressedScale: 0.98))
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.42)
        .accessibilityIdentifier(accessibilityID)
    }
}
