import AVFoundation
import PhotosUI
import UIKit
import SwiftUI

struct AddWatchSheet: View {
    var onStageChange: (AddWatchStage) -> Void = { _ in }

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var stage: AddWatchStage = AddWatchFlow.initialStage
    @State private var identification: WatchIdentificationResult?
    @State private var photoData: Data?
    @State private var sampleID: String?
    @State private var query = ""
    @State private var brand = ""
    @State private var model = ""
    @State private var reference = ""
    @State private var purchasePrice = ""
    @State private var estimatedValue = ""
    @State private var notes = ""
    @State private var hasBox: Bool?
    @State private var hasPapers: Bool?
    @State private var identifyingFinished = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            switch stage {
            case .camera:
                AddWatchCaptureView(
                    onSample: { sample in
                        sampleID = sample.id
                        photoData = nil
                        identify()
                    },
                    onPhoto: { data in
                        sampleID = nil
                        photoData = data
                        identify()
                    },
                    onSearch: { move(to: AddWatchFlow.stageAfterOpeningSearch()) },
                    onDismiss: close
                )
            case .search:
                AddWatchSearchView(
                    query: $query,
                    onSelectReference: selectSample,
                    onBack: { move(to: .camera) },
                    onManual: openManualConfirm
                )
            case .building:
                BuildingCollectionView(
                    sample: sampleID.flatMap { WatchCatalog.reference(id: $0) },
                    photoData: photoData,
                    match: (identification?.catalogID ?? sampleID).flatMap { WatchCatalog.reference(id: $0) },
                    onFinished: {
                        identifyingFinished = true
                        finishIdentifyingIfReady()
                    }
                )
                .overlay(alignment: .topTrailing) {
                    CloseIconButton(accessibilityID: "add-watch-close", action: close)
                        .environment(\.colorScheme, .dark)
                        .padding(AppTheme.Space.md)
                }
            case .result:
                WatchScanResultView(
                    result: WatchScanCatalog.result(
                        from: identification ?? PlaceholderWatchIdentifier.identify(sampleID: sampleID, photoData: photoData),
                        sample: sampleID.flatMap { WatchCatalog.reference(id: $0) }
                    ),
                    photoData: photoData,
                    onContinue: { move(to: AddWatchFlow.stageAfterResult()) }
                )
                .background { WatchDetailStage().ignoresSafeArea() }
                .overlay(alignment: .topTrailing) {
                    CloseIconButton(accessibilityID: "add-watch-close", action: close)
                        .environment(\.colorScheme, .dark)
                        .padding(AppTheme.Space.md)
                }
            case .confirm:
                AhaMomentView(
                    identification: identification,
                    photoData: photoData,
                    artwork: identification?.artworkStyle ?? .generic,
                    brand: $brand,
                    model: $model,
                    reference: $reference,
                    purchasePrice: $purchasePrice,
                    estimatedValue: $estimatedValue,
                    notes: $notes,
                    hasBox: $hasBox,
                    hasPapers: $hasPapers,
                    collectionTotalCents: appState.collectionValueCents + ConfirmWatchPresentation.watchValueCents(
                        estimatedValue: estimatedValue,
                        identification: identification
                    ),
                    errorMessage: errorMessage,
                    onConfirm: save
                )
                // Scrolled content stops under the close button instead of covering it and the status bar.
                .mask { Rectangle().ignoresSafeArea(edges: .bottom) }
                .padding(.top, AppTheme.TapTarget.minimum)
                .overlay(alignment: .topTrailing) {
                    CloseIconButton(accessibilityID: "add-watch-close", action: close)
                        .environment(\.colorScheme, .dark)
                        .padding(.horizontal, AppTheme.Space.md)
                }
                .background { WatchDetailStage().ignoresSafeArea() }
            }
        }
        .animation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion), value: stage)
        .onAppear { onStageChange(stage) }
        .onChange(of: stage) { _, newStage in
            onStageChange(newStage)
        }
    }

    private func move(to next: AddWatchStage) {
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion) ?? AppTheme.Motion.snappy) {
            stage = next
        }
    }

    private func selectSample(_ sample: SampleWatchReference) {
        sampleID = sample.id
        photoData = nil
        identify()
    }

    private func openManualConfirm() {
        identification = PlaceholderWatchIdentifier.identify(sampleID: nil, photoData: nil)
        brand = ""
        model = ""
        reference = ""
        purchasePrice = ""
        estimatedValue = ""
        notes = ""
        hasBox = nil
        hasPapers = nil
        move(to: .confirm)
    }

    private func identify() {
        identifyingFinished = false
        identification = nil
        move(to: AddWatchFlow.stageAfterCapture())
        Task {
            let result = await appState.identify(sampleID: sampleID, photoData: photoData)
            await MainActor.run {
                identification = result
                brand = result.brand
                model = result.model
                reference = result.referenceNumber
                estimatedValue = String(result.estimatedMarketValueCents / 100)
                notes = ""
                hasBox = nil
                hasPapers = nil
                finishIdentifyingIfReady()
            }
        }
    }

    private func finishIdentifyingIfReady() {
        guard identifyingFinished, identification != nil, stage == .building else { return }
        move(to: AddWatchFlow.stageAfterIdentification())
    }

    private func save() {
        errorMessage = nil
        guard appState.canAddWatch else {
            close()
            appState.presentPaywall(.featureGate)
            return
        }
        let valueCents = CurrencyMath.cents(fromDollarString: estimatedValue) ?? identification?.estimatedMarketValueCents ?? 0
        var photoPath: String?
        if let photoData {
            photoPath = try? appState.savePhoto(photoData, watchID: UUID())
        }
        let draft = WatchDraft(
            brand: brand.isEmpty ? "Unknown" : brand,
            model: model.isEmpty ? "Watch" : model,
            reference: reference,
            costCents: CurrencyMath.cents(fromDollarString: purchasePrice),
            identificationStatus: identification?.confidence == 0 ? .manual : .identified,
            identificationConfidence: identification?.confidence,
            artworkStyle: identification?.artworkStyle ?? .generic,
            photoPath: photoPath,
            estimatedMarketValueCents: valueCents,
            historicalSeries: identification?.historicalSeries ?? [],
            hasBox: hasBox,
            hasPapers: hasPapers,
            personalNotes: notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? nil
                : notes.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        do {
            try appState.addWatch(draft)
            close()
        } catch {
            errorMessage = "This plan is at its watch limit."
            appState.presentPaywall(.featureGate)
        }
    }

    private func close() {
        WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
    }
}

/// White-with-shadow search stage reached from the camera viewfinder.
struct AddWatchSearchView: View {
    @Binding var query: String
    var onSelectReference: (SampleWatchReference) -> Void
    var onBack: () -> Void
    var onManual: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
        VStack(spacing: 0) {
            HStack(spacing: AppTheme.Space.sm) {
                BareHeaderIconButton(
                    systemImage: "chevron.left",
                    accessibilityID: "add-watch-search-back",
                    accessibilityLabel: "Back to camera",
                    action: onBack
                )
                HStack(spacing: AppTheme.Space.xs) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppTheme.Color.textTertiary)
                    TextField("Search watches or ref...", text: $query)
                        .font(AppTheme.Typography.callout)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .accessibilityIdentifier("add-watch-search")
                }
                .padding(.horizontal, AppTheme.Space.sm)
                .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.minimum)
                .watchSearchField()

                BareHeaderIconButton(
                    systemImage: "plus",
                    accessibilityID: "enter-manually",
                    accessibilityLabel: "Enter watch manually",
                    action: onManual
                )
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.sm)
            .padding(.bottom, AppTheme.Space.sm)

            ScrollView {
                searchResults
                    .padding(.horizontal, AppTheme.Space.md)
                    .padding(.bottom, AppTheme.Space.lg)
            }
            .scrollIndicators(.hidden)
        }
            Color.clear
                .frame(width: 1, height: 1)
                .accessibilityElement()
                .accessibilityIdentifier("add-watch-search-stage")
        }
        .watchScreenBackground()
    }

    private var matches: [SampleWatchReference] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return Array(WatchCatalog.references.prefix(12))
        }
        return WatchCatalog.search(trimmed)
    }

    @ViewBuilder
    private var searchResults: some View {
        if matches.isEmpty {
            Text("No catalog watches match that search.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, AppTheme.Space.md)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(matches.enumerated()), id: \.element.id) { index, sample in
                    Button {
                        Haptics.selection()
                        onSelectReference(sample)
                    } label: {
                        catalogReferenceRow(sample, showsDivider: index < matches.count - 1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("add-watch-catalog-\(sample.id)")
                    .accessibilityLabel(sample.displayName)
                }
            }
        }
    }

    private func catalogReferenceRow(_ sample: SampleWatchReference, showsDivider: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: AppTheme.Space.sm) {
                WatchArtworkView(sample: sample, size: AppTheme.Layout.watchRowArtwork, presentation: .plain)
                VStack(alignment: .leading, spacing: 3) {
                    Text(WatchNameFormatting.displayTitle(brand: sample.brand, model: sample.model))
                        .font(AppTheme.Typography.watchRowTitle)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(1)
                    Text(sample.referenceNumber)
                        .font(AppTheme.Typography.watchRowReference)
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                WatchListMoney(cents: sample.estimatedMarketValueCents)
            }
            .padding(.vertical, AppTheme.Layout.watchRowVerticalPadding)
            .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.minimum, alignment: .leading)
            .contentShape(Rectangle())

            if showsDivider {
                HairlineDivider()
                    .padding(.leading, AppTheme.Layout.watchRowArtwork + AppTheme.Space.sm)
            }
        }
    }
}


/// Camera-first Add Watch stage. Option 3 Halide HUD: full-bleed preview,
/// bare close / torch, centered reticle, white shutter, and one Search glyph.
struct AddWatchCaptureView: View {
    var onSample: (SampleWatchReference) -> Void
    var onPhoto: (Data) -> Void
    var onSearch: () -> Void
    var onDismiss: () -> Void

    @AppStorage("hasUsedCameraSearch") private var hasUsedSearch = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var showPhotoPicker = false
    @State private var cameraAuthorized = false
    @State private var capturedPreview: UIImage?
    @State private var torchOn = false
    @State private var libraryThumbnail: UIImage?

    private var usesSimulatorCapture: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        !UIImagePickerController.isSourceTypeAvailable(.camera)
        #endif
    }

    var body: some View {
        ZStack {
            livePreview
                .ignoresSafeArea()

            bottomScrim
                .ignoresSafeArea(edges: .bottom)

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: AppTheme.Space.md)
                reticle
                Spacer(minLength: AppTheme.Space.md)
                shutterRow
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.xs)
            .padding(.bottom, AppTheme.Space.xl)
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .photosPicker(isPresented: $showPhotoPicker, selection: $pickerItem, matching: .images)
        .onAppear(perform: prepareCamera)
        .onChange(of: pickerItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    await MainActor.run {
                        libraryThumbnail = UIImage(data: data)
                        onPhoto(data)
                    }
                }
            }
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "add-watch-camera-stage")
        }
    }

    private var livePreview: some View {
        ZStack {
            Color.black
            if let capturedPreview {
                Image(uiImage: capturedPreview)
                    .resizable()
                    .scaledToFill()
            } else if usesSimulatorCapture {
                Color.black
            } else if cameraAuthorized {
                CameraPreviewView(torchOn: torchOn) { data in
                    if let data {
                        onPhoto(data)
                    }
                }
            } else {
                cameraDenied
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "add-watch-viewfinder")
        }
    }

    private var bottomScrim: some View {
        VStack {
            Spacer()
            LinearGradient(
                colors: [Color.black.opacity(0), Color.black.opacity(0.72)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: AppTheme.Layout.cameraHUDScrimHeight)
        }
        .allowsHitTesting(false)
    }

    private var topBar: some View {
        HStack {
            CameraHUDIconButton(
                systemImage: "xmark",
                accessibilityID: "add-watch-close",
                accessibilityLabel: "Close",
                action: onDismiss
            )
            Spacer()
            CameraHUDIconButton(
                systemImage: torchOn ? "bolt.fill" : "bolt.slash",
                accessibilityID: "add-watch-torch",
                accessibilityLabel: torchOn ? "Turn flash off" : "Turn flash on",
                isActive: torchOn
            ) {
                torchOn.toggle()
            }
        }
    }

    private var reticle: some View {
        VStack(spacing: AppTheme.Space.sm) {
            RoundedRectangle(cornerRadius: AppTheme.Layout.cameraReticleRadius, style: .continuous)
                .stroke(Color.white.opacity(0.42), lineWidth: AppTheme.Layout.cameraReticleStroke)
                .frame(width: AppTheme.Layout.cameraReticle, height: AppTheme.Layout.cameraReticle)
                .accessibilityHidden(true)
            Text(AddWatchFlow.cameraAlignCaption)
                .font(AppTheme.Typography.inter(size: 13, weight: .regular, relativeTo: .caption))
                .foregroundStyle(Color.white.opacity(0.62))
        }
    }

    private var cameraDenied: some View {
        VStack(spacing: AppTheme.Space.sm) {
            Text("Camera access is off")
                .font(AppTheme.Typography.headline)
                .foregroundStyle(.white)
            Text("Choose a photo from your library, or search the catalog.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(.white.opacity(0.72))
                .multilineTextAlignment(.center)
                .padding(.horizontal, AppTheme.Space.lg)
        }
    }

    private var shutterRow: some View {
        HStack {
            Button {
                Haptics.lightImpact()
                showPhotoPicker = true
            } label: {
                libraryThumb
            }
            .buttonStyle(QuietButtonStyle())
            .accessibilityLabel("Choose from library")
            .accessibilityIdentifier("add-watch-library")

            Spacer()

            Button(action: fireShutter) {
                ZStack {
                    Circle()
                        .stroke(Color.white, lineWidth: 3.5)
                        .frame(width: AppTheme.Layout.cameraShutter, height: AppTheme.Layout.cameraShutter)
                    Circle()
                        .fill(Color.white)
                        .frame(
                            width: AppTheme.Layout.cameraShutterInner,
                            height: AppTheme.Layout.cameraShutterInner
                        )
                }
                .frame(width: AppTheme.TapTarget.button, height: AppTheme.TapTarget.button)
            }
            .buttonStyle(TactileButtonStyle())
            .accessibilityLabel("Capture watch")
            .accessibilityIdentifier("add-watch-shutter")

            Spacer()

            CameraHUDIconButton(
                systemImage: "magnifyingglass",
                accessibilityID: "add-watch-open-search",
                accessibilityLabel: "Search",
                glyphSize: AppTheme.Layout.cameraSearchGlyph
            ) {
                hasUsedSearch = true
                onSearch()
            }
            .overlay(alignment: .topTrailing) {
                if !hasUsedSearch { searchTip }
            }
        }
    }

    /// Shows until the collector opens search once.
    private var searchTip: some View {
        Text("Or search by name")
            .font(AppTheme.Typography.inter(size: 14, weight: .semibold, relativeTo: .subheadline))
            .foregroundStyle(.black)
            .padding(.horizontal, AppTheme.Space.sm)
            .padding(.vertical, AppTheme.Space.xs)
            .background(.white, in: Capsule())
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: "arrowtriangle.down.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.white)
                    .offset(x: -16, y: 9)
            }
            .fixedSize()
            .offset(y: -48)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var libraryThumb: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white.opacity(0.12))
            if let libraryThumbnail {
                Image(uiImage: libraryThumbnail)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "photo.on.rectangle")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.white)
            }
        }
        .frame(width: AppTheme.Layout.cameraLibraryThumb, height: AppTheme.Layout.cameraLibraryThumb)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.white.opacity(0.55), lineWidth: 1)
        }
        .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
        .contentShape(Rectangle())
    }

    private func fireShutter() {
        Haptics.mediumImpact()
        if usesSimulatorCapture {
            onSample(SampleWatchCatalog.rolexSubmariner)
            return
        }
        NotificationCenter.default.post(name: .timeboxCaptureWatchPhoto, object: nil)
    }

    private func prepareCamera() {
        guard !usesSimulatorCapture else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            cameraAuthorized = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async { cameraAuthorized = granted }
            }
        default:
            cameraAuthorized = false
        }
    }
}

/// Bare white HUD glyph with a 44 pt hit target and no circular well.
private struct CameraHUDIconButton: View {
    let systemImage: String
    var accessibilityID: String
    var accessibilityLabel: String
    var glyphSize: CGFloat = AppTheme.Layout.cameraHUDGlyph
    var isActive: Bool = false
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.lightImpact()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: glyphSize, weight: .semibold))
                .foregroundStyle(Color.white.opacity(isActive ? 1 : 0.92))
                .offset(ButtonGlyph.opticalOffset(for: systemImage))
                .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(QuietButtonStyle())
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier(accessibilityID)
    }
}

extension Notification.Name {
    static let timeboxCaptureWatchPhoto = Notification.Name("timeboxCaptureWatchPhoto")
}

/// Live camera preview for device capture. One session owns preview and stills.
struct CameraPreviewView: UIViewRepresentable {
    var torchOn: Bool = false
    var onPhoto: ((Data?) -> Void)? = nil

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        context.coordinator.onPhoto = onPhoto
        context.coordinator.attach(to: view)
        context.coordinator.setTorch(torchOn)
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        context.coordinator.onPhoto = onPhoto
        context.coordinator.setTorch(torchOn)
    }

    static func dismantleUIView(_ uiView: PreviewView, coordinator: Coordinator) {
        coordinator.stop()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, AVCapturePhotoCaptureDelegate {
        var onPhoto: ((Data?) -> Void)?
        private let session = AVCaptureSession()
        private let output = AVCapturePhotoOutput()
        private let sessionQueue = DispatchQueue(label: "timebox.camera.session")
        private var observer: NSObjectProtocol?
        private var device: AVCaptureDevice?

        func attach(to view: PreviewView) {
            view.previewLayer.session = session
            view.previewLayer.videoGravity = .resizeAspectFill
            observer = NotificationCenter.default.addObserver(
                forName: .timeboxCaptureWatchPhoto,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.capture()
            }
            sessionQueue.async { [weak self, session, output] in
                session.beginConfiguration()
                session.sessionPreset = .photo
                if let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                   let input = try? AVCaptureDeviceInput(device: device),
                   session.canAddInput(input) {
                    session.addInput(input)
                    self?.device = device
                }
                if session.canAddOutput(output) {
                    session.addOutput(output)
                }
                session.commitConfiguration()
                if !session.isRunning {
                    session.startRunning()
                }
            }
        }

        func setTorch(_ on: Bool) {
            sessionQueue.async { [weak self] in
                guard let device = self?.device, device.hasTorch else { return }
                do {
                    try device.lockForConfiguration()
                    device.torchMode = on ? .on : .off
                    device.unlockForConfiguration()
                } catch {
                    return
                }
            }
        }

        func capture() {
            sessionQueue.async { [session, output] in
                guard session.isRunning else { return }
                output.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
            }
        }

        func stop() {
            if let observer {
                NotificationCenter.default.removeObserver(observer)
            }
            setTorch(false)
            sessionQueue.async { [session] in
                if session.isRunning {
                    session.stopRunning()
                }
            }
        }

        func photoOutput(
            _ output: AVCapturePhotoOutput,
            didFinishProcessingPhoto photo: AVCapturePhoto,
            error: Error?
        ) {
            let data = photo.fileDataRepresentation()
            DispatchQueue.main.async {
                self.onPhoto?(data)
            }
        }
    }

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}

