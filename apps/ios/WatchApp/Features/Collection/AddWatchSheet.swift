import AVFoundation
import PhotosUI
import UIKit
import SwiftUI

struct AddWatchSheet: View {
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
                    onCatalog: { move(to: AddWatchFlow.stageAfterOpeningCatalog()) },
                    onManual: openManualConfirm,
                    onDismiss: close
                )
            case .search:
                AddWatchSearchView(
                    query: $query,
                    onSelectReference: selectSample,
                    onBack: { move(to: .camera) },
                    onDismiss: close
                )
            case .catalog:
                WatchCatalogBrowser(
                    query: $query,
                    searchAccessibilityID: "add-watch-search",
                    cameraAccessibilityID: "add-watch-camera",
                    dismissAccessibilityID: "add-watch-close",
                    customTitle: "Enter manually",
                    customAccessibilityID: "enter-manually",
                    catalogRowPrefix: "add-watch-catalog-",
                    showsCameraLeading: false,
                    onSelectReference: selectSample,
                    onCustom: openManualConfirm,
                    onPhoto: { data in
                        sampleID = nil
                        photoData = data
                        identify()
                    },
                    onDismiss: close,
                    onBack: { move(to: .camera) }
                )
            case .building:
                BuildingCollectionView(
                    sample: sampleID.flatMap { WatchCatalog.reference(id: $0) },
                    photoData: photoData,
                    onFinished: {
                        identifyingFinished = true
                        finishIdentifyingIfReady()
                    }
                )
                .watchScreenBackground()
                .overlay(alignment: .topTrailing) {
                    CloseIconButton(accessibilityID: "add-watch-close", action: close)
                        .padding(AppTheme.Space.md)
                }
            case .result:
                WatchScanResultView(
                    result: WatchScanCatalog.result(
                        from: identification ?? PlaceholderWatchIdentifier.identify(sampleID: sampleID, photoData: photoData),
                        sample: sampleID.flatMap { WatchCatalog.reference(id: $0) }
                    ),
                    photoData: photoData,
                    continueAccessibilityID: "scan-result-continue",
                    onContinue: { move(to: AddWatchFlow.stageAfterResult()) }
                )
                .padding(.top, AppTheme.Space.lg)
                .watchScreenBackground()
                .overlay(alignment: .topTrailing) {
                    CloseIconButton(accessibilityID: "add-watch-close", action: close)
                        .padding(AppTheme.Space.md)
                }
            case .confirm:
                AhaMomentView(
                    identification: identification,
                    artwork: identification?.artworkStyle ?? .generic,
                    brand: $brand,
                    model: $model,
                    reference: $reference,
                    purchasePrice: $purchasePrice,
                    estimatedValue: $estimatedValue,
                    notes: $notes,
                    collectionTotalCents: appState.collectionValueCents + ConfirmWatchPresentation.watchValueCents(
                        estimatedValue: estimatedValue,
                        identification: identification
                    ),
                    errorMessage: errorMessage,
                    onConfirm: save
                )
                .watchScreenBackground()
                .overlay(alignment: .topTrailing) {
                    CloseIconButton(accessibilityID: "add-watch-close", action: close)
                        .padding(AppTheme.Space.md)
                }
            }
        }
        .animation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion), value: stage)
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
    var onDismiss: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
        VStack(spacing: 0) {
            HStack(spacing: AppTheme.Space.sm) {
                CircularIconButton(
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

                CloseIconButton(accessibilityID: "add-watch-close", action: onDismiss)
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


/// Camera-first Add Watch stage. Device builds show a live preview; Simulator
/// uses a sample-watch viewfinder with a shutter and photo-library path.
struct AddWatchCaptureView: View {
    var onSample: (SampleWatchReference) -> Void
    var onPhoto: (Data) -> Void
    var onSearch: () -> Void
    var onCatalog: () -> Void
    var onManual: () -> Void
    var onDismiss: () -> Void

    @State private var sampleIndex = 0
    @State private var pickerItem: PhotosPickerItem?
    @State private var showPhotoPicker = false
    @State private var cameraAuthorized = false
    @State private var capturedPreview: UIImage?

    private var samples: [SampleWatchReference] { SampleWatchCatalog.all }

    private var currentSample: SampleWatchReference {
        samples[sampleIndex % max(samples.count, 1)]
    }

    private var usesSimulatorCapture: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        !UIImagePickerController.isSourceTypeAvailable(.camera)
        #endif
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Spacer(minLength: AppTheme.Space.sm)
            viewfinder
            Spacer(minLength: AppTheme.Space.sm)
            secondaryPaths
            shutterRow
        }
        .padding(.bottom, AppTheme.Space.md)
        .watchScreenBackground()
        .photosPicker(isPresented: $showPhotoPicker, selection: $pickerItem, matching: .images)
        .onAppear(perform: prepareCamera)
        .onChange(of: pickerItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    await MainActor.run { onPhoto(data) }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("add-watch-camera-stage")
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Photograph the watch")
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                Text("Fill the frame with the dial, then tap the shutter.")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
            Spacer(minLength: AppTheme.Space.sm)
            CloseIconButton(accessibilityID: "add-watch-close", action: onDismiss)
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.top, AppTheme.Space.sm)
    }

    private var viewfinder: some View {
        ZStack {
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .fill(Color.black.opacity(0.88))

            if let capturedPreview {
                Image(uiImage: capturedPreview)
                    .resizable()
                    .scaledToFill()
            } else if usesSimulatorCapture {
                simulatorPreview
            } else if cameraAuthorized {
                CameraPreviewView { data in
                    if let data {
                        onPhoto(data)
                    }
                }
            } else {
                cameraDenied
            }

            ViewfinderCorners()
                .stroke(Color.white.opacity(0.92), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .padding(18)
        }
        .frame(maxWidth: .infinity)
        .frame(height: AppTheme.Layout.cameraViewfinder)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
        .padding(.horizontal, AppTheme.Space.md)
        .accessibilityIdentifier("add-watch-viewfinder")
    }

    private var simulatorPreview: some View {
        VStack(spacing: AppTheme.Space.sm) {
            WatchArtworkView(sample: currentSample, size: 168, presentation: .plain)
            Text(currentSample.displayName)
                .font(AppTheme.Typography.headline)
                .tracking(AppTheme.Tracking.headline)
                .foregroundStyle(.white)
            Text(currentSample.referenceNumber)
                .font(AppTheme.Typography.watchRowReference)
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(.white.opacity(0.72))
        }
        .accessibilityIdentifier("add-watch-simulator-preview")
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

    private var secondaryPaths: some View {
        HStack(spacing: AppTheme.Space.sm) {
            SecondaryButton(
                title: "Search",
                systemImage: "magnifyingglass",
                accessibilityID: "add-watch-open-search",
                action: onSearch
            )
            SecondaryButton(
                title: "Scroll catalog",
                systemImage: "square.grid.2x2",
                accessibilityID: "add-watch-open-catalog",
                action: onCatalog
            )
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.bottom, AppTheme.Space.md)
    }

    private var shutterRow: some View {
        VStack(spacing: AppTheme.Space.xs) {
            HStack {
                CircularIconButton(
                    systemImage: "photo.on.rectangle",
                    kind: .porcelainNeutral,
                    accessibilityID: "add-watch-library",
                    accessibilityLabel: "Choose from library"
                ) {
                    showPhotoPicker = true
                }

                Spacer()

                Button(action: fireShutter) {
                    ZStack {
                        Circle()
                            .fill(Color.white)
                            .frame(width: AppTheme.Layout.cameraShutter, height: AppTheme.Layout.cameraShutter)
                        Circle()
                            .stroke(AppTheme.Color.accent, lineWidth: 4)
                            .frame(width: AppTheme.Layout.cameraShutter - 10, height: AppTheme.Layout.cameraShutter - 10)
                    }
                    .frame(width: AppTheme.TapTarget.button, height: AppTheme.TapTarget.button)
                }
                .buttonStyle(TactileButtonStyle())
                .accessibilityLabel("Capture watch")
                .accessibilityIdentifier("add-watch-shutter")

                Spacer()

                if usesSimulatorCapture {
                    CircularIconButton(
                        systemImage: "arrow.triangle.2.circlepath",
                        kind: .porcelainNeutral,
                        accessibilityID: "add-watch-next-sample",
                        accessibilityLabel: "Next sample watch"
                    ) {
                        sampleIndex = (sampleIndex + 1) % samples.count
                        Haptics.selection()
                    }
                } else {
                    Color.clear.frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                }
            }
            .padding(.horizontal, AppTheme.Space.lg)

            TextLinkButton(title: "Enter manually", accessibilityID: "enter-manually", action: onManual)
        }
    }

    private func fireShutter() {
        Haptics.mediumImpact()
        if usesSimulatorCapture {
            onSample(currentSample)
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

extension Notification.Name {
    static let timeboxCaptureWatchPhoto = Notification.Name("timeboxCaptureWatchPhoto")
}

/// Live camera preview for device capture. One session owns preview and stills.
struct CameraPreviewView: UIViewRepresentable {
    var onPhoto: ((Data?) -> Void)? = nil

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        context.coordinator.onPhoto = onPhoto
        context.coordinator.attach(to: view)
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        context.coordinator.onPhoto = onPhoto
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
            sessionQueue.async { [session, output] in
                session.beginConfiguration()
                session.sessionPreset = .photo
                if let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                   let input = try? AVCaptureDeviceInput(device: device),
                   session.canAddInput(input) {
                    session.addInput(input)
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

private struct ViewfinderCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let length: CGFloat = 28
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + length))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + length, y: rect.minY))
        path.move(to: CGPoint(x: rect.maxX - length, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + length))
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - length))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - length, y: rect.maxY))
        path.move(to: CGPoint(x: rect.minX + length, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - length))
        return path
    }
}
