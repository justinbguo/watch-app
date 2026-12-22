import SwiftUI

/// Reusable in-app pop-up. Spring scale + fade backdrop, tap-outside dismiss,
/// and a crisp close control. Prefer this over a native sheet when the surface
/// should feel like a card sitting on the current screen.
struct CustomPopupOverlay<Content: View>: View {
    @Binding var isPresented: Bool
    var accessibilityID: String = "custom-popup"
    var closeAccessibilityID: String = "custom-popup-close"
    var closeAccessibilityLabel: String = "Close"
    private let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    init(
        isPresented: Binding<Bool>,
        accessibilityID: String = "custom-popup",
        closeAccessibilityID: String = "custom-popup-close",
        closeAccessibilityLabel: String = "Close",
        @ViewBuilder content: () -> Content
    ) {
        self._isPresented = isPresented
        self.accessibilityID = accessibilityID
        self.closeAccessibilityID = closeAccessibilityID
        self.closeAccessibilityLabel = closeAccessibilityLabel
        self.content = content()
    }

    var body: some View {
        ZStack {
            backdrop
            popupCard
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(accessibilityID)
        .accessibilityAddTraits(.isModal)
    }

    private var backdrop: some View {
        Color.black
            .opacity(colorScheme == .dark ? 0.62 : 0.38)
            .ignoresSafeArea()
            .onTapGesture(perform: dismiss)
            .accessibilityLabel("Dismiss")
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("\(accessibilityID)-backdrop")
    }

    private var popupCard: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer(minLength: 0)
                CloseIconButton(
                    accessibilityID: closeAccessibilityID,
                    accessibilityLabel: closeAccessibilityLabel,
                    action: dismiss
                )
            }
            .padding(.horizontal, AppTheme.Space.sm)
            .padding(.top, AppTheme.Space.sm)

            content
                .padding(.horizontal, AppTheme.Space.md)
                .padding(.bottom, AppTheme.Space.md)
        }
        .frame(maxWidth: AppTheme.Layout.customPopupMaxWidth)
        .tactileCard(cornerRadius: AppTheme.Radius.lg)
        .padding(.horizontal, AppTheme.Space.md)
        .transition(popupTransition)
    }

    private var popupTransition: AnyTransition {
        if reduceMotion {
            return .opacity
        }
        return .asymmetric(
            insertion: .opacity.combined(with: .scale(scale: 0.96)),
            removal: .opacity.combined(with: .scale(scale: 0.98))
        )
    }

    private func dismiss() {
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion) ?? AppTheme.Motion.quick) {
            isPresented = false
        }
    }
}

extension View {
    /// Presents `CustomPopupOverlay` above the current screen.
    func customPopup<PopupContent: View>(
        isPresented: Binding<Bool>,
        accessibilityID: String = "custom-popup",
        closeAccessibilityID: String = "custom-popup-close",
        @ViewBuilder content: @escaping () -> PopupContent
    ) -> some View {
        modifier(
            CustomPopupPresenter(
                isPresented: isPresented,
                accessibilityID: accessibilityID,
                closeAccessibilityID: closeAccessibilityID,
                popupContent: content
            )
        )
    }
}

private struct CustomPopupPresenter<PopupContent: View>: ViewModifier {
    @Binding var isPresented: Bool
    var accessibilityID: String
    var closeAccessibilityID: String
    var popupContent: () -> PopupContent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay {
                if isPresented {
                    CustomPopupOverlay(
                        isPresented: $isPresented,
                        accessibilityID: accessibilityID,
                        closeAccessibilityID: closeAccessibilityID,
                        content: popupContent
                    )
                    .transition(.opacity)
                    .zIndex(20)
                }
            }
            .animation(
                AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion),
                value: isPresented
            )
    }
}
