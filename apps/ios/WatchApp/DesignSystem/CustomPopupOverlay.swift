import SwiftUI
import UIKit

/// Compact cards sit in the middle of the screen. Full cards host multi-step
/// flows such as Add Watch, Compose, and Edit.
enum CustomPopupStyle: String, Equatable {
    case card
    case fullCard

    /// Compact cards hug their content. Full cards fill the overlay on purpose.
    var hugsContent: Bool {
        self == .card
    }
}

/// Closes a custom pop-up. Former sheet views read this instead of relying on
/// the native presentation dismiss action.
struct WatchPresentedDismissAction {
    let handler: () -> Void

    func callAsFunction() {
        handler()
    }
}

private struct WatchPresentedDismissKey: EnvironmentKey {
    static let defaultValue: WatchPresentedDismissAction? = nil
}

extension EnvironmentValues {
    var watchPresentedDismiss: WatchPresentedDismissAction? {
        get { self[WatchPresentedDismissKey.self] }
        set { self[WatchPresentedDismissKey.self] = newValue }
    }
}

/// Shared dismiss helper for views that used to live in a native sheet.
enum WatchPresentedDismiss {
    static func close(
        presented: WatchPresentedDismissAction?,
        system: DismissAction
    ) {
        if let presented {
            presented()
        } else {
            system()
        }
    }
}

/// Reusable in-app pop-up. Spring scale + fade backdrop, tap-outside dismiss,
/// drag-down dismiss, and a crisp close control. Prefer this over a native sheet.
struct CustomPopupOverlay<Content: View>: View {
    @Binding var isPresented: Bool
    var style: CustomPopupStyle = .card
    var accessibilityID: String = "custom-popup"
    var closeAccessibilityID: String = "custom-popup-close"
    var closeAccessibilityLabel: String = "Close"
    var showsCloseButton: Bool = true
    var allowsBackdropDismiss: Bool = true
    var allowsDragDismiss: Bool = true
    private let content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var dragOffset: CGFloat = 0

    init(
        isPresented: Binding<Bool>,
        style: CustomPopupStyle = .card,
        accessibilityID: String = "custom-popup",
        closeAccessibilityID: String = "custom-popup-close",
        closeAccessibilityLabel: String = "Close",
        showsCloseButton: Bool = true,
        allowsBackdropDismiss: Bool = true,
        allowsDragDismiss: Bool = true,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self._isPresented = isPresented
        self.style = style
        self.accessibilityID = accessibilityID
        self.closeAccessibilityID = closeAccessibilityID
        self.closeAccessibilityLabel = closeAccessibilityLabel
        self.showsCloseButton = showsCloseButton
        self.allowsBackdropDismiss = allowsBackdropDismiss
        self.allowsDragDismiss = allowsDragDismiss
        self.content = content
    }

    var body: some View {
        GeometryReader { proxy in
            let safeArea = windowSafeArea
            ZStack {
                backdrop
                popupCard(in: proxy.size, safeArea: safeArea)
            }
            .padding(.top, safeArea.top)
            .padding(.bottom, safeArea.bottom)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(accessibilityID)
        .accessibilityAddTraits(.isModal)
        .environment(\.watchPresentedDismiss, WatchPresentedDismissAction(handler: dismiss))
    }

    private var backdrop: some View {
        Color.black
            .opacity(colorScheme == .dark ? 0.62 : 0.38)
            .ignoresSafeArea()
            .onTapGesture {
                guard allowsBackdropDismiss else { return }
                dismiss()
            }
            .accessibilityLabel("Dismiss")
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("\(accessibilityID)-backdrop")
    }

    @ViewBuilder
    private func popupCard(in size: CGSize, safeArea: EdgeInsets) -> some View {
        switch style {
        case .card:
            compactCard(in: size, safeArea: safeArea)
        case .fullCard:
            fullCard
        }
    }

    private func compactCard(in size: CGSize, safeArea: EdgeInsets) -> some View {
        let maxHeight = max(
            0,
            size.height
                - safeArea.top
                - safeArea.bottom
                - (AppTheme.Layout.customPopupCardInset * 2)
        )
        return ViewThatFits(in: .vertical) {
            cardBody
                .fixedSize(horizontal: false, vertical: true)
            ScrollView {
                cardBody
            }
            .scrollIndicators(.hidden)
            .frame(height: maxHeight)
        }
        .frame(maxWidth: AppTheme.Layout.customPopupMaxWidth)
        .tactileCard(cornerRadius: AppTheme.Radius.lg)
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.sm)
        .offset(y: max(0, dragOffset))
        .gesture(dragGesture)
        .transition(popupTransition)
    }

    private var fullCard: some View {
        cardBody
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(AppTheme.Color.canvas)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
            .padding(.horizontal, AppTheme.Space.xs)
            .padding(.top, AppTheme.Space.sm)
            .padding(.bottom, AppTheme.Space.xs)
            .offset(y: max(0, dragOffset))
            .gesture(dragGesture)
            .transition(fullCardTransition)
    }

    private var cardBody: some View {
        VStack(spacing: 0) {
            if style == .fullCard {
                Capsule()
                    .fill(AppTheme.Color.hairline)
                    .frame(width: 36, height: 5)
                    .padding(.top, AppTheme.Space.sm)
                    .accessibilityHidden(true)
            }

            if showsCloseButton {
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
            }

            content()
                .padding(.horizontal, style == .card ? AppTheme.Space.md : 0)
                .padding(.bottom, style == .card ? AppTheme.Space.md : 0)
                .frame(
                    maxWidth: .infinity,
                    maxHeight: style == .fullCard ? .infinity : nil,
                    alignment: .top
                )
        }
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

    private var fullCardTransition: AnyTransition {
        if reduceMotion {
            return .opacity
        }
        return .asymmetric(
            insertion: .opacity.combined(with: .move(edge: .bottom)).combined(with: .scale(scale: 0.98)),
            removal: .opacity.combined(with: .move(edge: .bottom))
        )
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard allowsDragDismiss else { return }
                dragOffset = max(0, value.translation.height)
            }
            .onEnded { value in
                guard allowsDragDismiss else {
                    dragOffset = 0
                    return
                }
                if value.translation.height > 120 || value.predictedEndTranslation.height > 220 {
                    dismiss()
                } else {
                    withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion) ?? AppTheme.Motion.snappy) {
                        dragOffset = 0
                    }
                }
            }
    }

    private func dismiss() {
        dragOffset = 0
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion) ?? AppTheme.Motion.quick) {
            isPresented = false
        }
    }

    /// Overlay layout ignores safe area so the backdrop can cover the status
    /// bar. Cards still inset by the window safe area so close controls never
    /// collide with the battery or Dynamic Island.
    private var windowSafeArea: EdgeInsets {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first
        let insets = window?.safeAreaInsets ?? .zero
        return EdgeInsets(
            top: insets.top,
            leading: insets.left,
            bottom: insets.bottom,
            trailing: insets.right
        )
    }
}

extension View {
    /// Presents `CustomPopupOverlay` above the current screen.
    func customPopup<PopupContent: View>(
        isPresented: Binding<Bool>,
        style: CustomPopupStyle = .card,
        accessibilityID: String = "custom-popup",
        closeAccessibilityID: String = "custom-popup-close",
        showsCloseButton: Bool = true,
        allowsBackdropDismiss: Bool = true,
        allowsDragDismiss: Bool = true,
        @ViewBuilder content: @escaping () -> PopupContent
    ) -> some View {
        modifier(
            CustomPopupPresenter(
                isPresented: isPresented,
                style: style,
                accessibilityID: accessibilityID,
                closeAccessibilityID: closeAccessibilityID,
                showsCloseButton: showsCloseButton,
                allowsBackdropDismiss: allowsBackdropDismiss,
                allowsDragDismiss: allowsDragDismiss,
                popupContent: content
            )
        )
    }

    /// Presents `CustomPopupOverlay` for an optional identifiable item.
    func customPopup<Item: Identifiable, PopupContent: View>(
        item: Binding<Item?>,
        style: CustomPopupStyle = .fullCard,
        accessibilityID: String = "custom-popup",
        closeAccessibilityID: String = "custom-popup-close",
        showsCloseButton: Bool = true,
        allowsBackdropDismiss: Bool = true,
        allowsDragDismiss: Bool = true,
        @ViewBuilder content: @escaping (Item) -> PopupContent
    ) -> some View {
        let isPresented = Binding<Bool>(
            get: { item.wrappedValue != nil },
            set: { presented in
                if !presented {
                    item.wrappedValue = nil
                }
            }
        )
        return customPopup(
            isPresented: isPresented,
            style: style,
            accessibilityID: accessibilityID,
            closeAccessibilityID: closeAccessibilityID,
            showsCloseButton: showsCloseButton,
            allowsBackdropDismiss: allowsBackdropDismiss,
            allowsDragDismiss: allowsDragDismiss
        ) {
            if let value = item.wrappedValue {
                content(value)
            }
        }
    }
}

private struct CustomPopupPresenter<PopupContent: View>: ViewModifier {
    @Binding var isPresented: Bool
    var style: CustomPopupStyle
    var accessibilityID: String
    var closeAccessibilityID: String
    var showsCloseButton: Bool
    var allowsBackdropDismiss: Bool
    var allowsDragDismiss: Bool
    var popupContent: () -> PopupContent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay {
                if isPresented {
                    CustomPopupOverlay(
                        isPresented: $isPresented,
                        style: style,
                        accessibilityID: accessibilityID,
                        closeAccessibilityID: closeAccessibilityID,
                        showsCloseButton: showsCloseButton,
                        allowsBackdropDismiss: allowsBackdropDismiss,
                        allowsDragDismiss: allowsDragDismiss
                    ) {
                        popupContent()
                    }
                    .transition(.opacity)
                    .zIndex(20)
                }
            }
            .animation(
                AppTheme.Motion.resolved(
                    style == .fullCard ? AppTheme.Motion.reveal : AppTheme.Motion.snappy,
                    reduceMotion: reduceMotion
                ),
                value: isPresented
            )
    }
}
