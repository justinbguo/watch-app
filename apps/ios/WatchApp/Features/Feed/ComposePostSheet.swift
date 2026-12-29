import PhotosUI
import SwiftUI

struct ComposePostSheet: View {
    private enum Stage {
        case edit
        case camera
        case watches
    }

    private enum Anchor: Hashable {
        case media
        case caption
        case rating
    }

    private static let defaultRatingTenths = 80

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var stage: Stage = .edit
    @State private var subject: ComposeSubject?
    @State private var photoData: Data?
    @State private var photoIsWristShot = false
    @State private var caption = ""
    @State private var ratingTenths: Int?
    @State private var showPhotoPicker = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var torchOn = false
    @State private var mediaError: String?
    @State private var captionError: String?
    @State private var publishError: String?
    @State private var scrollTarget: Anchor?
    @FocusState private var isCaptionFocused: Bool
    /// Set while the edited post still shows the photo it already had.
    @State private var keptPhotoPath: String?
    @State private var hasLoadedPost = false

    /// `nil` writes a new post.
    var editing: FeedPost?

    private var hasMedia: Bool { photoData != nil || subject != nil }

    var body: some View {
        ZStack {
            (stage == .camera ? Color.black : AppTheme.Color.canvas)
                .ignoresSafeArea()

            // Stays mounted: a rebuilt caption field renders its text without Dynamic Type scaling.
            editor
                .opacity(stage == .edit ? 1 : 0)
                .allowsHitTesting(stage == .edit)
                .accessibilityHidden(stage != .edit)

            switch stage {
            case .edit:
                EmptyView()
            case .camera:
                camera
            case .watches:
                watchPicker
            }
        }
        .onAppear(perform: loadEditedPost)
        .photosPicker(isPresented: $showPhotoPicker, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { await loadPhoto(item) }
        }
    }

    // MARK: - Editor

    private var editor: some View {
        VStack(spacing: 0) {
            header(title: editing == nil ? "New post" : "Edit post") {
                CloseIconButton(accessibilityID: "feed-compose-close", action: close)
            }

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                        media.id(Anchor.media)
                        captionField.id(Anchor.caption)
                        rating.id(Anchor.rating)
                    }
                    .padding(.horizontal, AppTheme.Space.md)
                    .padding(.top, AppTheme.Space.sm)
                    .padding(.bottom, AppTheme.Space.lg)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .onGeometryChange(for: CGFloat.self) { $0.size.height - $0.safeAreaInsets.bottom } action: { _ in
                    // The keyboard and the dock cover the caption once a preview sits above it.
                    // Until the page has shrunk, there is no room to scroll the caption clear of them.
                    if isCaptionFocused { scrollTarget = .caption }
                }
                .onChange(of: scrollTarget) { _, target in
                    guard let target else { return }
                    withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.morph, reduceMotion: reduceMotion)) {
                        proxy.scrollTo(target, anchor: target == .media ? .top : .center)
                    }
                    scrollTarget = nil
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                if let publishError {
                    ComposeErrorLabel(text: publishError, accessibilityID: "feed-compose-publish-error")
                }
                PrimaryButton(title: editing == nil ? "Publish" : "Save", accessibilityID: "feed-compose-publish", action: publish)
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.sm)
            .padding(.bottom, AppTheme.Space.md)
            .background(AppTheme.Color.canvas.ignoresSafeArea(edges: .bottom))
        }
    }

    private var media: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            if hasMedia {
                preview
            } else {
                Text("What are you posting?")
                    .font(AppTheme.Typography.title3)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityAddTraits(.isHeader)
            }

            HStack(spacing: AppTheme.Space.xs) {
                ComposeSourceButton(
                    title: "Gallery",
                    systemImage: "photo.on.rectangle",
                    accessibilityLabel: "Choose a photo from your gallery",
                    accessibilityID: "feed-compose-gallery",
                    isSelected: photoData != nil && !photoIsWristShot
                ) {
                    showPhotoPicker = true
                }
                ComposeSourceButton(
                    title: "Wrist shot",
                    systemImage: "camera",
                    accessibilityLabel: "Take a wrist shot",
                    accessibilityID: "feed-compose-camera",
                    isSelected: photoData != nil && photoIsWristShot
                ) {
                    show(.camera)
                }
                ComposeSourceButton(
                    title: "Pick a watch",
                    systemImage: "square.grid.2x2",
                    accessibilityLabel: "Choose a watch from your collection or wishlist",
                    accessibilityID: "feed-compose-watches",
                    isSelected: subject != nil
                ) {
                    show(.watches)
                }
            }

            if let mediaError {
                ComposeErrorLabel(text: mediaError, accessibilityID: "feed-compose-media-error")
            }
        }
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            WristShotArtworkView(
                style: subject?.artworkStyle ?? .generic,
                photoData: photoData,
                watchName: subject?.displayName,
                brand: subject?.brand,
                model: subject?.model,
                reference: subject?.reference,
                height: AppTheme.Layout.composePreviewHeight
            )

            HStack(spacing: AppTheme.Space.sm) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(subject?.displayName ?? "Photo")
                        .font(AppTheme.Typography.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .accessibilityIdentifier("feed-compose-subject")
                    Text(subject?.sourceLabel ?? "Pick a watch to name it.")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                Spacer(minLength: 0)
                Button {
                    Haptics.selection()
                    removeMedia()
                } label: {
                    Text(photoData == nil ? "Remove" : "Remove photo")
                        .font(AppTheme.Typography.captionEmphasis)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .frame(minHeight: AppTheme.TapTarget.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(QuietButtonStyle())
                .fixedSize()
                .accessibilityIdentifier("feed-compose-remove")
            }
        }
    }

    private var captionField: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            Text("Caption")
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.Color.textSecondary)
            TextField("Say something about it", text: $caption, axis: .vertical)
                .lineLimit(4...)
                .font(AppTheme.Typography.body)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .focused($isCaptionFocused)
                .accessibilityLabel("Caption")
                .accessibilityIdentifier("feed-compose-caption")
                .padding(AppTheme.Space.sm)
                .watchInputField()
                .onChange(of: caption) { _, _ in captionError = nil }
            if let captionError {
                ComposeErrorLabel(text: captionError, accessibilityID: "feed-compose-caption-error")
            }
        }
    }

    @ViewBuilder
    private var rating: some View {
        if let tenths = ratingTenths {
            VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                HStack(spacing: AppTheme.Space.xs) {
                    ratingTitle("Rating", systemImage: "star.fill")
                    Spacer(minLength: 0)
                    Text(FeedRating.label(tenths: tenths))
                        .font(AppTheme.Typography.mono(size: 18, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .accessibilityIdentifier("feed-compose-rating-value")
                    BareHeaderIconButton(
                        systemImage: "xmark",
                        accessibilityID: "feed-compose-rating-remove",
                        accessibilityLabel: "Remove rating",
                        foreground: AppTheme.Color.textSecondary,
                        glyphSize: 13,
                        action: { ratingTenths = nil }
                    )
                }
                Slider(value: ratingBinding, in: 0...10, step: 0.1)
                    .tint(AppTheme.Color.accent)
                    .accessibilityLabel("Rating")
                    .accessibilityValue(FeedRating.label(tenths: tenths))
                    .accessibilityIdentifier("feed-compose-rating")
            }
        } else {
            Button {
                Haptics.selection()
                isCaptionFocused = false
                ratingTenths = Self.defaultRatingTenths
                DispatchQueue.main.async { scrollTarget = .rating }
            } label: {
                HStack(spacing: AppTheme.Space.xs) {
                    ratingTitle("Add a rating", systemImage: "star")
                    Spacer(minLength: 0)
                    Text("Optional")
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                .frame(minHeight: AppTheme.TapTarget.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(QuietButtonStyle())
            .accessibilityIdentifier("feed-compose-rating-add")
        }
    }

    private func ratingTitle(_ title: String, systemImage: String) -> some View {
        HStack(spacing: AppTheme.Space.xs) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .accessibilityHidden(true)
            Text(title)
                .font(AppTheme.Typography.headline)
        }
        .foregroundStyle(AppTheme.Color.textPrimary)
    }

    // MARK: - Camera

    private var camera: some View {
        ZStack {
            WristShotCameraPreview(
                torchOn: torchOn,
                deniedMessage: "Choose a photo from your library instead.",
                onPhoto: { attach($0, isWristShot: true) }
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                header(title: "Wrist shot", foreground: .white) { backButton(foreground: .white) }
                WristShotCameraHUD(
                    title: subject?.displayName,
                    titleAccessibilityID: "feed-compose-camera-watch",
                    idPrefix: "feed-compose",
                    torchOn: $torchOn,
                    simulatorImageName: subject?.bundledImageName ?? "watch-rolex-submariner-124060",
                    onLibrary: { showPhotoPicker = true },
                    onSimulatorPhoto: { data in
                        if let data { attach(data, isWristShot: true) }
                    }
                )
            }
        }
    }

    // MARK: - Watches

    private var watchPicker: some View {
        VStack(spacing: 0) {
            header(title: "Choose a watch") { backButton(foreground: AppTheme.Color.textPrimary) }
            ComposeWatchPicker(
                selection: subject,
                startsOnWishlist: startsOnWishlist
            ) { picked in
                subject = picked
                mediaError = nil
                show(.edit)
            }
        }
    }

    private var startsOnWishlist: Bool {
        if case .wishlist = subject { return true }
        return appState.watches.isEmpty && !appState.wishlist.isEmpty
    }

    // MARK: - Chrome

    private func header<Leading: View>(
        title: String,
        foreground: Color = AppTheme.Color.textPrimary,
        @ViewBuilder leading: () -> Leading
    ) -> some View {
        Text(title)
            .font(AppTheme.Typography.headline)
            .tracking(AppTheme.Tracking.headline)
            .foregroundStyle(foreground)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("feed-compose-title")
            .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.minimum)
            .overlay(alignment: .leading) { leading() }
            .padding(.horizontal, AppTheme.Space.sm)
            .padding(.vertical, AppTheme.Space.xs)
    }

    private func backButton(foreground: Color) -> some View {
        BareHeaderIconButton(
            systemImage: "chevron.left",
            accessibilityID: "feed-compose-back",
            accessibilityLabel: "Back",
            foreground: foreground,
            glyphSize: 18,
            action: { show(.edit) }
        )
    }

    // MARK: - Actions

    private var saveVerb: String { editing == nil ? "publishing" : "saving" }

    private func loadEditedPost() {
        guard let editing, !hasLoadedPost else { return }
        hasLoadedPost = true
        caption = editing.description ?? ""
        ratingTenths = editing.ratingTenths
        subject = editedSubject(editing)
        if let path = editing.photoPath, let data = appState.photoData(for: path) {
            photoData = data
            keptPhotoPath = path
        }
    }

    private func editedSubject(_ post: FeedPost) -> ComposeSubject? {
        if let watch = appState.watches.first(where: { $0.id == post.watchID }) { return .owned(watch) }
        if let item = appState.wishlist.first(where: { $0.id == post.wishlistItemID }) { return .wishlist(item) }
        // A photo posted without a watch has no artwork to fall back on.
        guard let style = post.artworkStyle, style != .generic || post.watchID != nil else { return nil }
        return .past(post)
    }

    private var ratingBinding: Binding<Double> {
        Binding(
            get: { FeedRating.score(fromTenths: ratingTenths ?? Self.defaultRatingTenths) },
            set: { ratingTenths = FeedRating.tenths(fromScore: $0) }
        )
    }

    private func show(_ next: Stage) {
        isCaptionFocused = false
        torchOn = false
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion)) {
            stage = next
        }
    }

    private func attach(_ data: Data, isWristShot: Bool) {
        photoData = data
        keptPhotoPath = nil
        photoIsWristShot = isWristShot
        mediaError = nil
        if stage != .edit { show(.edit) }
    }

    private func removeMedia() {
        if photoData != nil {
            photoData = nil
            keptPhotoPath = nil
        } else {
            subject = nil
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem) async {
        let data = try? await item.loadTransferable(type: Data.self)
        // Cleared so the same photo can be picked again after a removal.
        pickerItem = nil
        if let data {
            attach(data, isWristShot: false)
        } else {
            if stage != .edit { show(.edit) }
            mediaError = "That photo did not load. Try another one."
        }
    }

    private func publish() {
        publishError = nil
        mediaError = hasMedia ? nil : "Add a photo or pick a watch before \(saveVerb)."
        captionError = caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Write a caption before \(saveVerb)."
            : nil
        if mediaError != nil || captionError != nil {
            Haptics.selection()
            if mediaError == nil { isCaptionFocused = true } else { isCaptionFocused = false }
            scrollTarget = mediaError == nil ? .caption : .media
            return
        }

        var draft = FeedPostDraft(
            watchName: subject?.displayName,
            artworkStyle: subject?.artworkStyle ?? .generic,
            photoData: keptPhotoPath == nil ? photoData : nil,
            keptPhotoPath: keptPhotoPath,
            caption: caption,
            ratingTenths: ratingTenths
        )
        switch subject {
        case .owned(let watch): draft.watchID = watch.id
        case .wishlist(let item): draft.wishlistItemID = item.id
        case .past, nil: break
        }
        do {
            if let editing {
                try appState.updateFeedPost(id: editing.id, with: draft)
            } else {
                _ = try appState.createFeedPost(draft)
            }
            Haptics.success()
            close()
        } catch {
            publishError = editing == nil
                ? "Your post did not publish. Try again."
                : "Your changes did not save. Try again."
        }
    }

    private func close() {
        WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
    }
}

private struct ComposeSourceButton: View {
    let title: String
    let systemImage: String
    let accessibilityLabel: String
    let accessibilityID: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.lightImpact()
            action()
        } label: {
            VStack(spacing: AppTheme.Space.xs) {
                Image(systemName: systemImage)
                    .font(.system(size: 20, weight: .semibold))
                    .frame(height: 24)
                    .accessibilityHidden(true)
                Text(title)
                    .font(AppTheme.Typography.captionEmphasis)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    // Three across cannot fit larger text, and each label would shrink by a different amount.
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
            .foregroundStyle(isSelected ? AppTheme.Color.accent : AppTheme.Color.textPrimary)
            .padding(.horizontal, AppTheme.Space.xxs)
            .frame(maxWidth: .infinity, minHeight: AppTheme.Layout.composeSourceHeight)
            .tactileCard(cornerRadius: AppTheme.Radius.md)
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(accessibilityID)
    }
}

private struct ComposeErrorLabel: View {
    let text: String
    let accessibilityID: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.xxs) {
            Image(systemName: "exclamationmark.circle.fill")
                .accessibilityHidden(true)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(accessibilityID)
        }
        .font(AppTheme.Typography.callout)
        .foregroundStyle(AppTheme.Color.negative)
    }
}
