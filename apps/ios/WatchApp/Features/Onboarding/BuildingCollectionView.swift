import SwiftUI

/// The collector's own photo stays on the inspection table until the server answers.
struct BuildingCollectionView: View {
    var sample: SampleWatchReference?
    var photoData: Data?
    var casebackData: Data? = nil
    var photoNamespace: Namespace.ID? = nil
    var outcome: ScanInspectionOutcome?
    var onFinished: () -> Void
    var onCancel: (() -> Void)? = nil

    @State private var finished = false

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: AppTheme.Space.xl) {
                    Group {
                        if photoData != nil {
                            ScanWaitingHeadline(kind: .identity, identifier: "building-title")
                        } else {
                        Text("Preparing your watch…")
                            .font(AppTheme.Typography.stepTitle)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("building-title")
                        }
                    }
                    .padding(.top, AppTheme.TapTarget.minimum)
                    Spacer(minLength: AppTheme.Space.sm)
                    if let photoData {
                        ScanInspectionPhotos(front: photoData, back: casebackData, namespace: photoNamespace, size: min(330, proxy.size.width - 48))
                    } else if let sample {
                        WatchArtworkView(sample: sample, size: 280, presentation: .plain)
                    }
                    VStack(spacing: AppTheme.Space.sm) {
                        HStack(spacing: AppTheme.Space.sm) {
                            ProgressView().tint(AppTheme.Color.accent).accessibilityHidden(true)
                            Text(photoData == nil ? "Opening the details" : "Dial, case and markings")
                                .font(AppTheme.Typography.callout)
                        }
                        Text(photoData == nil ? "" : "Finding the story in your photos.")
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    Spacer(minLength: AppTheme.Space.sm)
                }
                .padding(.horizontal, AppTheme.Space.lg)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .mask { Rectangle().ignoresSafeArea(edges: .bottom) }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let onCancel {
                OnboardingFooter(background: AppTheme.Color.canvas) {
                    TextLinkButton(title: "Cancel", accessibilityID: "scan-reading-cancel", action: onCancel)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .background { ScanPageBackground().ignoresSafeArea() }
        .background(alignment: .topLeading) { AccessibilityStageMarker(identifier: "building-collection") }
        .onChange(of: outcome, initial: true) { _, answer in
            guard answer != nil, !finished else { return }
            finished = true
            if answer != .noMatch { Haptics.success() }
            onFinished()
        }
    }
}

/// A completed identification, including an answer that needs clarification.
/// Kept as the flow's completion signal; there is no timed or spinning catalog reel.
enum ScanInspectionOutcome: Equatable {
    case catalog(SampleWatchReference)
    case scanned(WatchPicture, photo: Data?)
    case noMatch
}

/// Same photo and geometry identity across capture, inspection and the pending artwork result.
struct ScanCapturedPhoto: View {
    var data: Data
    var size: CGFloat
    var namespace: Namespace.ID? = nil

    var body: some View {
        Group {
            if let image = PhotoCache.image(from: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: min(AppTheme.Radius.lg, size * 0.08), style: .continuous))
            }
        }
        .modifier(ScanPhotoContinuity(namespace: namespace))
        .accessibilityHidden(true)
    }
}

private struct ScanPhotoContinuity: ViewModifier {
    var namespace: Namespace.ID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if let namespace, !reduceMotion {
            content.matchedGeometryEffect(id: "collector-scan-photo", in: namespace)
        } else { content }
    }
}
