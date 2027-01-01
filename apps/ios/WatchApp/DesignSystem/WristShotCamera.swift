import AVFoundation
import SwiftUI
import UIKit

enum WristShotCapture {
    static var usesSimulator: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }

    /// Stands in for a camera frame, since Simulator has no camera.
    static func simulatorPhoto(imageName: String?) -> Data? {
        let size = CGSize(width: 900, height: 600)
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor(red: 0.96, green: 0.95, blue: 0.93, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            if let watchImage = imageName.flatMap(UIImage.init(named:)) {
                let height: CGFloat = 520
                let width = height * watchImage.size.width / max(watchImage.size.height, 1)
                watchImage.draw(in: CGRect(
                    x: (size.width - width) / 2,
                    y: (size.height - height) / 2,
                    width: width,
                    height: height
                ))
            }
        }
        return image.jpegData(compressionQuality: 0.85)
    }
}

/// Full-bleed camera behind `WristShotCameraHUD`.
struct WristShotCameraPreview: View {
    var torchOn: Bool
    var deniedMessage: String
    @Binding var watchInFrame: Bool
    var onPhoto: (Data) -> Void

    @State private var cameraAuthorized = false

    var body: some View {
        ZStack {
            Color.black
            if WristShotCapture.usesSimulator {
                LinearGradient(
                    colors: [Color(white: 0.12), Color(white: 0.04)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else if cameraAuthorized {
                CameraPreviewView(torchOn: torchOn, onWatchInFrame: { watchInFrame = $0 }) { data in
                    guard let data else { return }
                    Haptics.mediumImpact()
                    onPhoto(data)
                }
            } else {
                VStack(spacing: AppTheme.Space.sm) {
                    Text("Camera access is off")
                        .font(AppTheme.Typography.headline)
                        .foregroundStyle(.white)
                    Text(deniedMessage)
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(Color.white.opacity(0.72))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, AppTheme.Space.lg)
                }
            }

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
        .onAppear(perform: requestAccess)
    }

    private func requestAccess() {
        guard !WristShotCapture.usesSimulator else { return }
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

/// Dial reticle, torch, library, and shutter. Identifiers start with `idPrefix`.
struct WristShotCameraHUD: View {
    var title: String?
    var titleAccessibilityID: String
    var idPrefix: String
    @Binding var torchOn: Bool
    var simulatorImageName: String?
    var trailingTitle: String?
    var caption = AddWatchFlow.cameraAlignCaption
    var shutterLabel = "Take wrist shot"
    var onTrailing: () -> Void = {}
    var onLibrary: () -> Void
    /// Simulator only. A device delivers its photo through `WristShotCameraPreview`.
    var watchInFrame = false
    var onSimulatorPhoto: (Data?) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if let title {
                    Text(title)
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(Color.white.opacity(0.82))
                        .lineLimit(1)
                        .accessibilityIdentifier(titleAccessibilityID)
                }
                Spacer()
                Button {
                    Haptics.selection()
                    torchOn.toggle()
                } label: {
                    Image(systemName: torchOn ? "bolt.fill" : "bolt.slash")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(torchOn ? AppTheme.Color.emerald : .white)
                        .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactileButtonStyle())
                .accessibilityLabel(torchOn ? "Turn flash off" : "Turn flash on")
                .accessibilityIdentifier("\(idPrefix)-torch")
            }
            .padding(.horizontal, AppTheme.Space.md)

            Spacer()

            VStack(spacing: AppTheme.Space.sm) {
                RoundedRectangle(cornerRadius: AppTheme.Layout.cameraReticleRadius, style: .continuous)
                    .stroke(watchInFrame ? AppTheme.Color.emerald : Color.white.opacity(0.55), lineWidth: AppTheme.Layout.cameraReticleStroke)
                    .frame(width: AppTheme.Layout.cameraReticle, height: AppTheme.Layout.cameraReticle)
                    .accessibilityHidden(true)

                Text(caption)
                    .font(AppTheme.Typography.inter(size: 13, weight: .regular, relativeTo: .caption))
                    .foregroundStyle(Color.white.opacity(0.72))
            }

            Spacer()

            HStack {
                libraryButton
                Spacer()
                shutterButton
                Spacer()
                trailingButton
            }
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.bottom, AppTheme.Space.lg)
        }
    }

    private var libraryButton: some View {
        Button {
            Haptics.lightImpact()
            onLibrary()
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white.opacity(0.14))
                Image(systemName: "photo.on.rectangle")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: AppTheme.Layout.cameraLibraryThumb, height: AppTheme.Layout.cameraLibraryThumb)
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.white.opacity(0.55), lineWidth: 1)
            }
            .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityLabel("Choose from library")
        .accessibilityIdentifier("\(idPrefix)-photo-pick")
    }

    private var shutterButton: some View {
        Button {
            Haptics.mediumImpact()
            if WristShotCapture.usesSimulator {
                onSimulatorPhoto(WristShotCapture.simulatorPhoto(imageName: simulatorImageName))
            } else {
                NotificationCenter.default.post(name: .timeboxCaptureWatchPhoto, object: nil)
            }
        } label: {
            ZStack {
                Circle()
                    .stroke(Color.white, lineWidth: 3.5)
                    .frame(width: AppTheme.Layout.cameraShutter, height: AppTheme.Layout.cameraShutter)
                Circle()
                    .fill(Color.white)
                    .frame(width: AppTheme.Layout.cameraShutterInner, height: AppTheme.Layout.cameraShutterInner)
            }
            .frame(width: AppTheme.TapTarget.button, height: AppTheme.TapTarget.button)
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityLabel(shutterLabel)
        .accessibilityIdentifier("\(idPrefix)-shutter")
    }

    @ViewBuilder
    private var trailingButton: some View {
        if let trailingTitle {
            Button(action: onTrailing) {
                Text(trailingTitle)
                    .font(AppTheme.Typography.inter(size: 15, weight: .medium, relativeTo: .callout))
                    .foregroundStyle(Color.white.opacity(0.88))
                    .frame(minWidth: AppTheme.TapTarget.minimum, minHeight: AppTheme.TapTarget.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(TactileButtonStyle())
            .accessibilityIdentifier("\(idPrefix)-next")
        } else {
            Color.clear
                .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                .accessibilityHidden(true)
        }
    }
}
