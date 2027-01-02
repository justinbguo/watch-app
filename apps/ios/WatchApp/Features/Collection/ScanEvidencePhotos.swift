import SwiftUI

/// Original captured evidence stays available even after the studio artwork has arrived.
struct ScanEvidencePhotos: View {
    var front: Data?
    var caseback: Data?
    @EnvironmentObject private var appState: AppState
    var onInspect: (Data, String) -> Void

    private enum PhotoSide: String { case front = "Front", back = "Caseback" }

    var body: some View {
        HStack(spacing: AppTheme.Space.md) {
            if let front { thumbnail(front, side: .front) }
            if let caseback { thumbnail(caseback, side: .back) }
            Spacer(minLength: 0)
        }
    }

    private func thumbnail(_ data: Data, side: PhotoSide) -> some View {
        Button {
            Haptics.lightImpact()
            onInspect(data, side.rawValue)
            appState.track("scan_evidence_photo_opened", properties: ["side": side == .front ? "front" : "caseback"])
        } label: {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                ScanCapturedPhoto(data: data, size: 88)
                Text(side.rawValue)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
        }
        .buttonStyle(QuietButtonStyle())
        .accessibilityLabel("Inspect \(side.rawValue.lowercased()) photo")
        .accessibilityIdentifier(side == .front ? "scan-evidence-front" : "scan-evidence-caseback")
    }
}

struct ScanEvidencePhotoViewer: View {
    let data: Data
    let title: String
    var onClose: () -> Void
    @State private var zoom: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1

    var body: some View {
        VStack(spacing: AppTheme.Space.md) {
            HStack {
                Text(title).font(AppTheme.Typography.title)
                Spacer()
                CloseIconButton(accessibilityID: "scan-evidence-close", action: onClose)
            }
            GeometryReader { proxy in
                ScrollView([.horizontal, .vertical]) {
                    if let image = PhotoCache.image(from: data) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(width: proxy.size.width * min(4, max(1, zoom * pinch)), height: proxy.size.height * min(4, max(1, zoom * pinch)))
                            .accessibilityLabel("Captured \(title.lowercased())")
                            .accessibilityIdentifier("scan-evidence-image")
                    }
                }
                .scrollIndicators(.hidden)
                .defaultScrollAnchor(.center)
                .simultaneousGesture(MagnifyGesture().updating($pinch) { value, state, _ in state = value.magnification }
                    .onEnded { zoom = min(4, max(1, zoom * $0.magnification)) })
            }
            Slider(value: $zoom, in: 1...4)
                .accessibilityLabel("Photo magnification")
                .accessibilityIdentifier("scan-evidence-zoom")
            Text("Pinch to zoom · Drag to inspect")
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.Color.textSecondary)
        }
        .padding(AppTheme.Space.lg)
        .background(AppTheme.Color.canvas)
    }
}
