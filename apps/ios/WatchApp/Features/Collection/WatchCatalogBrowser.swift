import PhotosUI
import SwiftUI
import UIKit

/// Headerless brand-segmented catalog used by Collection and Wishlist add flows.
struct WatchCatalogBrowser: View {
    @Binding var query: String
    var searchAccessibilityID: String
    var cameraAccessibilityID: String
    var dismissAccessibilityID: String
    var customTitle: String
    var customAccessibilityID: String
    var catalogRowPrefix: String
    var onSelectReference: (SampleWatchReference) -> Void
    var onCustom: () -> Void
    var onPhoto: (Data) -> Void
    var onDismiss: () -> Void

    @State private var selectedBrand = WatchCatalog.allBrandsTitle
    @State private var selectedLine: WatchCatalogLine?
    @State private var pickerItem: PhotosPickerItem?
    @State private var showPhotoPicker = false
    @State private var showCamera = false
    @State private var showCaptureChoices = false

    private let columns = [
        GridItem(.flexible(), spacing: AppTheme.Space.sm),
        GridItem(.flexible(), spacing: AppTheme.Space.sm)
    ]

    var body: some View {
        VStack(spacing: 0) {
            BrandSegmentTabs(
                brands: [WatchCatalog.allBrandsTitle] + WatchCatalog.brands,
                selection: $selectedBrand
            )
            .padding(.top, AppTheme.Space.sm)
            .onChange(of: selectedBrand) { _, _ in
                selectedLine = nil
            }

            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                    if isSearching {
                        searchResults
                    } else if let selectedLine {
                        lineReferences(selectedLine)
                    } else {
                        lineGrid
                    }

                    TextLinkButton(title: customTitle, accessibilityID: customAccessibilityID, action: onCustom)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, AppTheme.Space.lg)
                }
                .padding(.horizontal, AppTheme.Space.md)
                .padding(.top, AppTheme.Space.md)
                .animation(AppTheme.Motion.reveal, value: selectedLine?.id)
                .animation(AppTheme.Motion.morph, value: selectedBrand)
            }

            BottomSearchDock(
                query: $query,
                placeholder: "Search watches or ref...",
                leadingSystemImage: "camera",
                leadingAccessibilityLabel: "Take a picture",
                leadingAccessibilityID: cameraAccessibilityID,
                searchAccessibilityID: searchAccessibilityID,
                dismissAccessibilityID: dismissAccessibilityID,
                onLeading: beginCapture,
                onDismiss: onDismiss
            )
        }
        .watchScreenBackground()
        .photosPicker(isPresented: $showPhotoPicker, selection: $pickerItem, matching: .images)
        .fullScreenCover(isPresented: $showCamera) {
            CameraCaptureView { data in
                showCamera = false
                if let data {
                    onPhoto(data)
                }
            }
            .ignoresSafeArea()
        }
        .confirmationDialog("Add a watch photo", isPresented: $showCaptureChoices, titleVisibility: .visible) {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button("Take a picture") { showCamera = true }
            }
            Button("Choose from library") { showPhotoPicker = true }
            Button("Enter manually", action: onCustom)
            Button("Cancel", role: .cancel) {}
        }
        .onChange(of: pickerItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    await MainActor.run { onPhoto(data) }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("watch-catalog-browser")
    }

    private var isSearching: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var visibleLines: [WatchCatalogLine] {
        WatchCatalog.lines(brand: selectedBrand)
    }

    private var lineGrid: some View {
        LazyVGrid(columns: columns, spacing: AppTheme.Space.sm) {
            ForEach(visibleLines) { line in
                CatalogLineCard(line: line) {
                    selectedLine = line
                    query = ""
                }
            }
        }
    }

    private func lineReferences(_ line: WatchCatalogLine) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            Button {
                Haptics.lightImpact()
                selectedLine = nil
            } label: {
                HStack(spacing: AppTheme.Space.xs) {
                    SoftEnamelGlyphView(systemImage: "chevron.left", size: .compactPill, kind: .porcelain)
                    Text("\(line.brand) \(line.name)")
                        .font(AppTheme.Typography.headline)
                        .tracking(AppTheme.Tracking.headline)
                }
                .foregroundStyle(AppTheme.Color.textPrimary)
                .frame(minHeight: AppTheme.TapTarget.minimum, alignment: .leading)
            }
            .buttonStyle(SoftEnamelTextButtonStyle())
            .accessibilityIdentifier("catalog-line-back")

            ForEach(Array(line.references.enumerated()), id: \.element.id) { index, sample in
                Button {
                    Haptics.selection()
                    onSelectReference(sample)
                } label: {
                    catalogReferenceRow(sample, showsDivider: index < line.references.count - 1)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("\(catalogRowPrefix)\(sample.id)")
                .accessibilityLabel(sample.displayName)
            }
        }
    }

    private var searchResults: some View {
        let matches = WatchCatalog.search(query)
        return VStack(spacing: 0) {
            if matches.isEmpty {
                Text("No catalog watches match that search.")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, AppTheme.Space.md)
            } else {
                ForEach(Array(matches.enumerated()), id: \.element.id) { index, sample in
                    Button {
                        Haptics.selection()
                        onSelectReference(sample)
                    } label: {
                        catalogReferenceRow(sample, showsDivider: index < matches.count - 1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("\(catalogRowPrefix)\(sample.id)")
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
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(sample.referenceNumber)
                        .font(AppTheme.Typography.watchRowReference)
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                WatchListMoney(cents: sample.estimatedMarketValueCents)
                    .fixedSize(horizontal: true, vertical: false)
                    .layoutPriority(1)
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

    private func beginCapture() {
        showCaptureChoices = true
    }
}

struct CameraCaptureView: UIViewControllerRepresentable {
    var onFinish: (Data?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinish: onFinish)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let onFinish: (Data?) -> Void

        init(onFinish: @escaping (Data?) -> Void) {
            self.onFinish = onFinish
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil)
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            let image = (info[.originalImage] as? UIImage)
            onFinish(image?.jpegData(compressionQuality: 0.86))
        }
    }
}
