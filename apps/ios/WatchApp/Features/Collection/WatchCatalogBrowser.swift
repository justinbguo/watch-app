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
    var showsCameraLeading: Bool = true
    var onSelectReference: (SampleWatchReference) -> Void
    var onCustom: () -> Void
    var onPhoto: (Data) -> Void
    var onDismiss: () -> Void
    var onBack: (() -> Void)? = nil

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
            if let onBack {
                HStack {
                    CircularIconButton(
                        systemImage: "chevron.left",
                        accessibilityID: "add-watch-catalog-back",
                        accessibilityLabel: "Back to camera",
                        action: onBack
                    )
                    Spacer()
                    CloseIconButton(accessibilityID: dismissAccessibilityID, action: onDismiss)
                }
                .padding(.horizontal, AppTheme.Space.md)
                .padding(.top, AppTheme.Space.xs)
            }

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
                    } else if selectedBrand == WatchCatalog.allBrandsTitle {
                        groupedAllCatalog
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
            .scrollIndicators(.hidden)

            BottomSearchDock(
                query: $query,
                placeholder: "Search watches or ref...",
                leadingSystemImage: showsCameraLeading ? "camera" : "chevron.left",
                leadingAccessibilityLabel: showsCameraLeading ? "Take a picture" : "Back to camera",
                leadingAccessibilityID: showsCameraLeading ? cameraAccessibilityID : "add-watch-camera",
                searchAccessibilityID: searchAccessibilityID,
                dismissAccessibilityID: onBack == nil ? dismissAccessibilityID : "add-watch-catalog-dock-close",
                onLeading: {
                    if showsCameraLeading {
                        beginCapture()
                    } else {
                        onBack?()
                    }
                },
                onDismiss: onDismiss
            )
        }
        .watchScreenBackground()
        .photosPicker(isPresented: $showPhotoPicker, selection: $pickerItem, matching: .images)
        .customPopup(
            isPresented: $showCamera,
            style: .fullCard,
            accessibilityID: "catalog-camera-popup",
            closeAccessibilityID: "catalog-camera-close",
            showsCloseButton: false
        ) {
            CatalogCameraPopup(
                onPhoto: { data in
                    showCamera = false
                    onPhoto(data)
                },
                onDismiss: { showCamera = false }
            )
        }
        .customPopup(
            isPresented: $showCaptureChoices,
            style: .card,
            accessibilityID: "catalog-capture-popup",
            closeAccessibilityID: "catalog-capture-close"
        ) {
            VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                Text("Add a watch photo")
                    .font(AppTheme.Typography.title3)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    PrimaryButton(title: "Take a picture", systemImage: "camera", accessibilityID: "catalog-take-picture") {
                        showCaptureChoices = false
                        showCamera = true
                    }
                }
                SecondaryButton(title: "Choose from library", systemImage: "photo", accessibilityID: "catalog-choose-library") {
                    showCaptureChoices = false
                    showPhotoPicker = true
                }
                SecondaryButton(title: customTitle, accessibilityID: "catalog-enter-manually", action: {
                    showCaptureChoices = false
                    onCustom()
                })
            }
        }
        .onChange(of: pickerItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    await MainActor.run { onPhoto(data) }
                }
            }
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "watch-catalog-browser")
        }
    }

    private var isSearching: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var visibleLines: [WatchCatalogLine] {
        WatchCatalog.lines(brand: selectedBrand)
    }

    private var groupedAllCatalog: some View {
        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                ForEach(WatchCatalog.linesGroupedByBrand()) { group in
                    VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                        Text(group.brand)
                            .font(AppTheme.Typography.title3)
                            .tracking(AppTheme.Tracking.title)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .accessibilityIdentifier(group.accessibilityIdentifier)
                            .accessibilityAddTraits(.isHeader)

                        LazyVGrid(columns: columns, spacing: AppTheme.Space.sm) {
                            ForEach(group.lines) { line in
                                CatalogLineCard(line: line, artworkSize: AppTheme.Layout.catalogAllArtwork) {
                                    selectedLine = line
                                    query = ""
                                }
                            }
                        }
                    }
                }
            }
            Color.clear
                .frame(width: 1, height: 1)
                .accessibilityElement()
                .accessibilityIdentifier("catalog-all-grouped")
        }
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

/// Compact camera surface used when Wishlist opens capture from the catalog dock.
private struct CatalogCameraPopup: View {
    var onPhoto: (Data) -> Void
    var onDismiss: () -> Void

    @State private var pickerItem: PhotosPickerItem?
    @State private var showPhotoPicker = false

    var body: some View {
        VStack(spacing: AppTheme.Space.md) {
            HStack {
                Text("Photograph the watch")
                    .font(AppTheme.Typography.title3)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                Spacer()
                CloseIconButton(accessibilityID: "catalog-camera-close", action: onDismiss)
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.sm)

            #if targetEnvironment(simulator)
            simulatorCapture
            #else
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                CameraPreviewView { data in
                    if let data { onPhoto(data) }
                }
                    .frame(height: AppTheme.Layout.cameraViewfinder)
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
                    .padding(.horizontal, AppTheme.Space.md)
                PrimaryButton(title: "Capture", systemImage: "camera", accessibilityID: "catalog-camera-shutter") {
                    NotificationCenter.default.post(name: .timeboxCaptureWatchPhoto, object: nil)
                }
                .padding(.horizontal, AppTheme.Space.md)
            } else {
                simulatorCapture
            }
            #endif

            SecondaryButton(title: "Choose from library", systemImage: "photo", accessibilityID: "catalog-camera-library") {
                showPhotoPicker = true
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.bottom, AppTheme.Space.md)
        }
        .watchScreenBackground()
        .photosPicker(isPresented: $showPhotoPicker, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    await MainActor.run { onPhoto(data) }
                }
            }
        }
    }

    private var simulatorCapture: some View {
        VStack(spacing: AppTheme.Space.md) {
            WatchArtworkView(sample: SampleWatchCatalog.rolexSubmariner, size: 168, presentation: .plain)
            PrimaryButton(title: "Use sample watch", accessibilityID: "catalog-camera-sample") {
                if let data = SampleWatchCatalog.rolexSubmariner.pngData() {
                    onPhoto(data)
                }
            }
        }
        .padding(.horizontal, AppTheme.Space.md)
    }
}

private extension SampleWatchReference {
    func pngData() -> Data? {
        let name = "watch-\(id)"
        return UIImage(named: name)?.pngData()
    }
}
