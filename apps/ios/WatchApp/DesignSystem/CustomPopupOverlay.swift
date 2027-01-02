import SwiftUI
import UIKit

/// Compact cards sit in the middle of the screen. Full cards host multi-step
/// flows such as Add Watch.
enum CustomPopupStyle: String, Equatable {
    case card
    case fullCard
    /// Edge-to-edge overlay with no outer card frame. Used by Share Collection,
    /// the Add Watch camera HUD, and the paywall.
    case fullScreen
    /// Bottom-anchored tray. Used by the edit screens and the Collector Pass invite gate.
    case tray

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
        ZStack(alignment: style == .tray ? .bottom : .center) {
            backdrop
            popupCard
            Color.clear
                .frame(width: 1, height: 1)
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityIdentifier(accessibilityID)
        }
        .environment(\.watchPresentedDismiss, WatchPresentedDismissAction(handler: dismiss))
    }

    private var backdrop: some View {
        Color.black
            .opacity(backdropOpacity)
            .ignoresSafeArea()
            .onTapGesture {
                guard allowsBackdropDismiss else { return }
                dismiss()
            }
            .accessibilityLabel("Dismiss")
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("\(accessibilityID)-backdrop")
    }

    private var backdropOpacity: Double {
        switch style {
        case .fullScreen:
            return 0
        case .tray:
            return colorScheme == .dark
                ? AppTheme.InviteTray.backdropDarkOpacity
                : AppTheme.InviteTray.backdropLightOpacity
        case .card, .fullCard:
            return colorScheme == .dark ? 0.62 : 0.38
        }
    }

    @ViewBuilder
    private var popupCard: some View {
        if style == .card {
            compactCard
        } else {
            edgeCard
        }
    }

    /// Tray, full card, and full screen share one view, so a flow keeps its state when its style changes between steps.
    /// Tray content stays inside the safe area, so it rides above the keyboard. Only the fill runs past it.
    private var edgeCard: some View {
        let fillsHeight = style != .tray
        return cardBody
            .frame(maxWidth: .infinity, maxHeight: fillsHeight ? .infinity : nil, alignment: .top)
            .background(alignment: .top) {
                if style == .tray {
                    UnevenRoundedRectangle(
                        topLeadingRadius: AppTheme.InviteTray.topRadius,
                        topTrailingRadius: AppTheme.InviteTray.topRadius,
                        style: .continuous
                    )
                    .fill(AppTheme.Color.inviteTraySurface)
                    .padding(.bottom, -AppTheme.Layout.trayOverrun)
                } else if style == .fullCard {
                    AppTheme.Color.canvas
                }
            }
            .clipShape(EdgeCardClip(cornerRadius: style == .fullCard ? AppTheme.Radius.lg : nil))
            .padding(.horizontal, style == .fullCard ? AppTheme.Space.xs : 0)
            .padding(.top, style == .fullScreen ? 0 : AppTheme.Space.lg)
            .padding(.bottom, style == .fullCard ? AppTheme.Space.xs : 0)
            .offset(y: max(0, dragOffset))
            .gesture(dragGesture, including: style == .fullScreen ? .subviews : .all)
            .transition(edgeTransition)
    }

    private var edgeTransition: AnyTransition {
        switch style {
        case .tray:
            return trayTransition
        case .fullCard:
            return fullCardTransition
        case .card, .fullScreen:
            return reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom))
        }
    }

    private var compactCard: some View {
        HugsContentHeight {
            ScrollView {
                cardBody
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: AppTheme.Layout.customPopupMaxWidth)
        .tactileCard(cornerRadius: AppTheme.Radius.lg)
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.sm)
        .offset(y: max(0, dragOffset))
        .gesture(dragGesture)
        .transition(popupTransition)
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

            if showsCloseButton && style != .fullScreen && style != .tray {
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
                .frame(maxWidth: .infinity, maxHeight: style == .fullCard || style == .fullScreen ? .infinity : nil, alignment: style == .fullScreen ? .center : .top)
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

    private var trayTransition: AnyTransition {
        if reduceMotion {
            return .opacity
        }
        return .asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal: .move(edge: .bottom).combined(with: .opacity)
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
}

/// Rounds the full card. Other styles draw past their bounds into the safe area, so they stay unclipped.
private struct EdgeCardClip: Shape {
    var cornerRadius: CGFloat?

    func path(in rect: CGRect) -> Path {
        guard let cornerRadius else {
            return Path(rect.insetBy(dx: -AppTheme.Layout.trayOverrun, dy: -AppTheme.Layout.trayOverrun))
        }
        return RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).path(in: rect)
    }
}

/// Sizes a scroll view to its content until space runs out, then lets it scroll.
/// `ViewThatFits` cannot do this: it swaps views when the keyboard opens, which
/// drops text focus and closes the keyboard again.
struct HugsContentHeight: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        let ideal = content.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: ideal.width, height: min(ideal.height, proposal.height ?? ideal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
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
                    style == .card ? AppTheme.Motion.snappy : AppTheme.Motion.reveal,
                    reduceMotion: reduceMotion
                ),
                value: isPresented
            )
    }
}
