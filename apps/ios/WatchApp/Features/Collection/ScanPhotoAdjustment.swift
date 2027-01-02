import SwiftUI
import UIKit

/// Geometry shared by the preview and export. Offsets are fractions of the square viewport.
struct ScanPhotoCrop: Equatable {
    var zoom: CGFloat = 1
    var offset: CGSize = .zero

    func displaySize(image: CGSize) -> CGSize {
        let scale = max(1 / image.width, 1 / image.height) * zoom
        return CGSize(width: image.width * scale, height: image.height * scale)
    }

    func clamped(image: CGSize) -> ScanPhotoCrop {
        var crop = self
        crop.zoom = min(4, max(1, zoom))
        let size = crop.displaySize(image: image)
        crop.offset.width = min((size.width - 1) / 2, max(-(size.width - 1) / 2, offset.width))
        crop.offset.height = min((size.height - 1) / 2, max(-(size.height - 1) / 2, offset.height))
        return crop
    }

    func sourceRect(image: CGSize) -> CGRect {
        let crop = clamped(image: image)
        let size = crop.displaySize(image: image)
        let scale = size.width / image.width
        return CGRect(x: ((size.width - 1) / 2 - crop.offset.width) / scale,
                      y: ((size.height - 1) / 2 - crop.offset.height) / scale,
                      width: 1 / scale, height: 1 / scale)
            .intersection(CGRect(origin: .zero, size: image))
    }

    func jpeg(from image: UIImage) -> Data? {
        guard let source = image.cgImage,
              let cropped = source.cropping(to: sourceRect(image: CGSize(width: source.width, height: source.height))) else { return nil }
        return UIImage(cgImage: cropped).jpegData(compressionQuality: 0.94)
    }

    static func rotated(_ image: UIImage) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width: image.size.height, height: image.size.width)
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            context.cgContext.translateBy(x: size.width / 2, y: size.height / 2)
            context.cgContext.rotate(by: .pi / 2)
            image.draw(in: CGRect(x: -image.size.width / 2, y: -image.size.height / 2,
                                  width: image.size.width, height: image.size.height))
        }
    }
}

/// Library-only adjustment, before quality checks or upload. No external editing dependency.
struct ScanPhotoAdjustmentView: View {
    let original: UIImage
    var isCaseback: Bool
    var onCancel: () -> Void
    var onUse: (Data) -> Void

    @EnvironmentObject private var appState: AppState
    @State private var rotated: UIImage?
    @State private var crop = ScanPhotoCrop()
    @State private var turns = 0
    @State private var exporting = false
    @State private var failed = false
    @State private var exportTask: Task<Void, Never>?
    @GestureState private var drag: CGSize = .zero
    @GestureState private var magnification: CGFloat = 1

    private var image: UIImage { rotated ?? original }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: AppTheme.Space.lg) {
                    Text(isCaseback ? "Keep the whole back and its markings in frame." : "Frame the watch. Keep the dial and case visible.")
                        .font(AppTheme.Typography.callout)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    viewport(side: min(proxy.size.width - 48, 360))
                    Text("Pinch to zoom · Drag to reposition")
                        .font(AppTheme.Typography.caption)
                    HStack(spacing: AppTheme.Space.lg) {
                        tool("Rotate", symbol: "rotate.right", id: "scan-adjust-rotate") {
                            rotated = ScanPhotoCrop.rotated(image)
                            turns = (turns + 1) % 4
                            crop = ScanPhotoCrop()
                        }
                        tool("Reset", symbol: "arrow.counterclockwise", id: "scan-adjust-reset") {
                            rotated = nil
                            turns = 0
                            crop = ScanPhotoCrop()
                        }
                    }
                    HStack {
                        Image(systemName: "minus.magnifyingglass")
                        Slider(value: $crop.zoom, in: 1...4) { editing in
                            if !editing { crop = crop.clamped(image: image.size) }
                        }
                        .tint(.white)
                        .accessibilityLabel("Photo zoom")
                        .accessibilityIdentifier("scan-adjust-zoom")
                        Image(systemName: "plus.magnifyingglass")
                    }
                    .padding(.horizontal, AppTheme.Space.sm)
                    if failed {
                        Text("This photo couldn’t be prepared. Try adjusting it again.")
                            .font(AppTheme.Typography.callout)
                    }
                }
                .padding(AppTheme.Space.lg)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .disabled(exporting)
        .onDisappear { exportTask?.cancel() }
        .foregroundStyle(.white)
        .background(Color.black.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack(alignment: .top) {
                Text("Adjust photo")
                    .font(AppTheme.Typography.title)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: AppTheme.Space.sm)
                CameraHUDIconButton(systemImage: "xmark", accessibilityID: "scan-adjust-cancel", accessibilityLabel: "Cancel photo adjustment", action: onCancel)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.vertical, AppTheme.Space.sm)
            .background(.black)
        }
        .safeAreaInset(edge: .bottom) {
            PrimaryButton(title: "Use photo", accessibilityID: "scan-adjust-use", isLoading: exporting, loadingTitle: "Preparing photo…") {
                exporting = true
                failed = false
                let selection = crop.clamped(image: image.size)
                let selectedImage = image
                exportTask = Task {
                    let jpeg = await Task.detached(priority: .userInitiated) { selection.jpeg(from: selectedImage) }.value
                    guard !Task.isCancelled else { return }
                    exporting = false
                    guard let jpeg else { failed = true; return }
                    appState.track("scan_photo_adjusted", properties: ["side": isCaseback ? "caseback" : "front", "rotated": "\(turns != 0)", "zoomed": "\(crop.zoom > 1)"])
                    onUse(jpeg)
                }
            }
            .padding(AppTheme.Space.lg)
            .background(.black)
        }
        .background(alignment: .topLeading) { AccessibilityStageMarker(identifier: "scan-photo-adjustment") }
    }

    private func viewport(side: CGFloat) -> some View {
        draggablePhoto(side: side)
            .accessibilityLabel("Photo crop preview")
            .accessibilityHint("Use the zoom slider, or photo positioning actions, to adjust the crop.")
            .accessibilityAction(named: "Move photo left") { movePhoto(x: -0.1, y: 0) }
            .accessibilityAction(named: "Move photo right") { movePhoto(x: 0.1, y: 0) }
            .accessibilityAction(named: "Move photo up") { movePhoto(x: 0, y: -0.1) }
            .accessibilityAction(named: "Move photo down") { movePhoto(x: 0, y: 0.1) }
            .accessibilityIdentifier("scan-adjust-preview")
    }

    private func draggablePhoto(side: CGFloat) -> some View {
        let selection = ScanPhotoCrop(zoom: crop.zoom * magnification,
                                     offset: CGSize(width: crop.offset.width + drag.width / side,
                                                    height: crop.offset.height + drag.height / side)).clamped(image: image.size)
        let size = selection.displaySize(image: image.size)
        return Image(uiImage: image)
            .resizable()
            .frame(width: size.width * side, height: size.height * side)
            .offset(x: selection.offset.width * side, y: selection.offset.height * side)
            .frame(width: side, height: side)
            .clipped()
            .overlay { ViewfinderCorners().stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 2, lineCap: .round)) }
            .contentShape(Rectangle())
            .gesture(DragGesture().updating($drag) { value, state, _ in state = value.translation }
                .onEnded { value in
                    crop.offset.width += value.translation.width / side
                    crop.offset.height += value.translation.height / side
                    crop = crop.clamped(image: image.size)
                })
            .simultaneousGesture(MagnifyGesture().updating($magnification) { value, state, _ in state = value.magnification }
                .onEnded { value in
                    crop.zoom *= value.magnification
                    crop = crop.clamped(image: image.size)
                })
    }

    private func movePhoto(x: CGFloat, y: CGFloat) {
        crop.offset.width += x
        crop.offset.height += y
        crop = crop.clamped(image: image.size)
    }

    private func tool(_ title: String, symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Label(title, systemImage: symbol)
                .font(AppTheme.Typography.callout)
                .frame(minHeight: 44)
        }
        .buttonStyle(QuietButtonStyle())
        .accessibilityIdentifier(id)
    }
}
