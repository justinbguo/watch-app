import SwiftUI
import UIKit

/// Card and option press. Buttons use `SoftEnamelButtonStyle` instead.
struct TactileButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(AppTheme.Motion.press, value: configuration.isPressed)
    }
}

enum SoftEnamelKind: Equatable {
    case emerald
    case porcelain
    case porcelainDestructive
    /// Porcelain geometry with a quiet gray label. Used for Message controls.
    case porcelainNeutral
}

enum SoftEnamelShape: Equatable {
    case roundedRect(CGFloat)
    case capsule
    case circle
}

enum SoftEnamelSize: Equatable {
    case primary
    case compactPill
    case filterPill
    case circular
    case tab

    var iconPointSize: CGFloat {
        switch self {
        case .primary: return 15
        case .compactPill: return 13
        case .filterPill: return 11
        case .circular: return 16
        case .tab: return 18
        }
    }

    var labelFont: Font {
        switch self {
        case .primary: return AppTheme.Typography.headline
        case .compactPill: return AppTheme.Typography.headline
        case .filterPill: return AppTheme.Typography.filterPill
        case .circular, .tab: return AppTheme.Typography.headline
        }
    }

    var iconLabelSpacing: CGFloat {
        switch self {
        case .primary: return AppTheme.Space.xs
        case .compactPill, .filterPill: return 6
        case .circular, .tab: return 0
        }
    }
}

enum SoftEnamelContent: Equatable {
    case text(String)
    case icon(String)
    case iconAndText(icon: String, title: String)

    var title: String? {
        switch self {
        case .text(let title), .iconAndText(_, let title): return title
        case .icon: return nil
        }
    }

    var systemImage: String? {
        switch self {
        case .icon(let name), .iconAndText(let name, _): return name
        case .text: return nil
        }
    }

    /// Icon-plus-label buttons always render a bare glyph. Circular wells around
    /// button icons are not part of the TimeBox button language.
    var usesBareIcon: Bool {
        systemImage != nil
    }

    /// Kept for call sites that still ask whether a control draws an icon well.
    var usesIconWell: Bool {
        false
    }

    static func isBareAddGlyph(_ icon: String) -> Bool {
        icon == "plus" || icon == "plus.circle" || icon == "plus.circle.fill"
    }
}

/// Optical nudges for asymmetric SF Symbols. Hit targets stay put.
enum SoftEnamelGlyph {
    static func opticalOffset(for systemImage: String) -> CGSize {
        switch systemImage {
        case "chevron.left":
            return CGSize(width: -1, height: 0)
        case "chevron.right":
            return CGSize(width: 1, height: 0)
        case "arrow.up":
            return CGSize(width: 0, height: -0.5)
        case "paperplane.fill":
            return CGSize(width: 1, height: -0.5)
        case "magnifyingglass":
            return CGSize(width: -0.5, height: -0.5)
        case "camera", "camera.fill":
            return CGSize(width: 0, height: 0.5)
        case "plus":
            return .zero
        case "xmark":
            return .zero
        case "pencil":
            return CGSize(width: 0.5, height: -0.5)
        case "trash":
            return CGSize(width: 0, height: 0.5)
        case "square.and.pencil":
            return CGSize(width: 0.5, height: 0)
        case "square.and.arrow.up":
            return CGSize(width: 0, height: -0.5)
        case "square.grid.2x2", "square.grid.3x3", "list.bullet":
            return .zero
        case "eye", "eye.slash":
            return CGSize(width: 0, height: 0.5)
        case "bubble.left", "bubble.left.and.bubble.right":
            return CGSize(width: 0, height: 0.5)
        case "crown.fill":
            return CGSize(width: 0, height: 0.5)
        case "heart", "heart.fill":
            return CGSize(width: 0, height: 0.5)
        case "rectangle.stack":
            return CGSize(width: 0, height: 0.5)
        case "ellipsis":
            return CGSize(width: 0, height: 0.5)
        default:
            return .zero
        }
    }

    static func labelColor(kind: SoftEnamelKind) -> Color {
        switch kind {
        case .emerald:
            return AppTheme.Color.buttonLabel
        case .porcelain, .porcelainNeutral:
            return AppTheme.Color.textPrimary
        case .porcelainDestructive:
            return AppTheme.Color.enamelDestructive
        }
    }
}

struct SoftEnamelGlyphView: View {
    let systemImage: String
    var size: SoftEnamelSize
    var kind: SoftEnamelKind

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size.iconPointSize, weight: .semibold))
            .imageScale(.medium)
            .offset(SoftEnamelGlyph.opticalOffset(for: systemImage))
            .accessibilityHidden(true)
    }
}

/// Centers text-only, icon-only, and bare icon + label as one visual unit.
struct SoftEnamelLabel: View {
    var content: SoftEnamelContent
    var size: SoftEnamelSize
    var kind: SoftEnamelKind
    var isLoading: Bool = false
    var foreground: Color? = nil

    var body: some View {
        ZStack {
            labelBody
                .opacity(isLoading ? 0 : 1)
            if isLoading {
                ProgressView()
                    .tint(foreground ?? SoftEnamelGlyph.labelColor(kind: kind == .emerald ? .emerald : .porcelain))
            }
        }
        .foregroundStyle(foreground ?? SoftEnamelGlyph.labelColor(kind: kind))
        .accessibilityHidden(isLoading)
    }

    @ViewBuilder
    private var labelBody: some View {
        switch content {
        case .text(let title):
            Text(title)
                .font(size.labelFont)
                .tracking(size == .filterPill ? AppTheme.Tracking.tight : AppTheme.Tracking.headline)
                .lineLimit(1)
        case .icon(let systemImage):
            SoftEnamelGlyphView(systemImage: systemImage, size: size, kind: kind)
        case .iconAndText(let systemImage, let title):
            HStack(spacing: size.iconLabelSpacing) {
                SoftEnamelGlyphView(systemImage: systemImage, size: size, kind: kind)
                Text(title)
                    .font(size.labelFont)
                    .tracking(AppTheme.Tracking.headline)
                    .lineLimit(1)
            }
        }
    }
}

struct SoftEnamelFill: View {
    var kind: SoftEnamelKind
    var shape: SoftEnamelShape
    var isPressed: Bool
    var compactGlow: Bool = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        switch shape {
        case .roundedRect(let radius):
            enamel(RoundedRectangle(cornerRadius: radius, style: .continuous))
        case .capsule:
            enamel(Capsule(style: .continuous))
        case .circle:
            enamel(Circle())
        }
    }

    private func enamel<S: InsettableShape>(_ shape: S) -> some View {
        shape
            .fill(fillGradient)
            .overlay {
                shape
                    .strokeBorder(specularGradient, lineWidth: AppTheme.SoftEnamel.specularLineWidth)
                    .mask(
                        LinearGradient(
                            colors: [.white, .white.opacity(0.15), .clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                    .allowsHitTesting(false)
            }
            .shadow(color: shadowColor, radius: shadowRadius, y: shadowY)
    }

    private var fillGradient: LinearGradient {
        LinearGradient(colors: fillColors, startPoint: .top, endPoint: .bottom)
    }

    private var fillColors: [Color] {
        switch kind {
        case .emerald:
            return isPressed
                ? [AppTheme.Color.enamelEmeraldPressedTop, AppTheme.Color.enamelEmeraldPressedBottom]
                : [AppTheme.Color.enamelEmeraldTop, AppTheme.Color.enamelEmeraldBottom]
        case .porcelain, .porcelainDestructive, .porcelainNeutral:
            return isPressed
                ? [AppTheme.Color.enamelPorcelainPressedTop, AppTheme.Color.enamelPorcelainPressedBottom]
                : [AppTheme.Color.enamelPorcelainTop, AppTheme.Color.enamelPorcelainBottom]
        }
    }

    private var specularGradient: LinearGradient {
        let topOpacity: Double
        switch kind {
        case .emerald:
            topOpacity = colorScheme == .dark ? 0.42 : 0.38
        case .porcelain, .porcelainDestructive, .porcelainNeutral:
            topOpacity = colorScheme == .dark ? 0.28 : 0.78
        }
        return LinearGradient(
            colors: [
                AppTheme.Color.enamelSpecular.opacity(topOpacity),
                AppTheme.Color.enamelSpecular.opacity(0.04)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var shadowColor: Color {
        switch kind {
        case .emerald:
            return AppTheme.Color.enamelGlow.opacity(colorScheme == .dark ? 0.34 : 0.28)
        case .porcelain, .porcelainDestructive, .porcelainNeutral:
            return Color.black.opacity(colorScheme == .dark ? 0.42 : 0.10)
        }
    }

    private var shadowRadius: CGFloat {
        switch kind {
        case .emerald:
            if compactGlow {
                return isPressed ? AppTheme.SoftEnamel.emeraldGlowCompactPressedRadius : AppTheme.SoftEnamel.emeraldGlowCompactRadius
            }
            return isPressed ? AppTheme.SoftEnamel.emeraldGlowPressedRadius : AppTheme.SoftEnamel.emeraldGlowRadius
        case .porcelain, .porcelainDestructive, .porcelainNeutral:
            if compactGlow {
                return isPressed ? AppTheme.SoftEnamel.porcelainShadowCompactPressedRadius : AppTheme.SoftEnamel.porcelainShadowCompactRadius
            }
            return isPressed ? AppTheme.SoftEnamel.porcelainShadowPressedRadius : AppTheme.SoftEnamel.porcelainShadowRadius
        }
    }

    private var shadowY: CGFloat {
        switch kind {
        case .emerald:
            if compactGlow {
                return isPressed ? AppTheme.SoftEnamel.emeraldGlowCompactPressedY : AppTheme.SoftEnamel.emeraldGlowCompactY
            }
            return isPressed ? AppTheme.SoftEnamel.emeraldGlowPressedY : AppTheme.SoftEnamel.emeraldGlowY
        case .porcelain, .porcelainDestructive, .porcelainNeutral:
            if compactGlow {
                return isPressed ? AppTheme.SoftEnamel.porcelainShadowCompactPressedY : AppTheme.SoftEnamel.porcelainShadowCompactY
            }
            return isPressed ? AppTheme.SoftEnamel.porcelainShadowPressedY : AppTheme.SoftEnamel.porcelainShadowY
        }
    }
}

struct SoftEnamelButtonStyle: ButtonStyle {
    var kind: SoftEnamelKind
    var shape: SoftEnamelShape
    /// Keep compact visuals (28 / 36 pt) while the tap target stays 44 pt.
    var expandsHitTarget: Bool = false
    /// Compact pills use a tighter glow so the selected capsule stays smooth.
    var compactGlow: Bool = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed && isEnabled
        configuration.label
            .background {
                SoftEnamelFill(kind: kind, shape: shape, isPressed: pressed, compactGlow: compactGlow)
            }
            .frame(
                minWidth: expandsHitTarget ? AppTheme.TapTarget.minimum : nil,
                minHeight: expandsHitTarget ? AppTheme.TapTarget.minimum : nil
            )
            .contentShape(Rectangle())
            .scaleEffect(pressed && !reduceMotion ? AppTheme.SoftEnamel.pressedScale : 1)
            .offset(y: pressed && !reduceMotion ? AppTheme.SoftEnamel.pressedSettle : 0)
            .animation(AppTheme.Motion.press, value: pressed)
    }
}

/// Brushed Steel chrome for the Collection `Add Watch` button. Satin vertical
/// gradient, a 1 pt edge, and a top highlight. The label stays ink and the
/// `plus` stays emerald, so the row reads quieter than the enamel CTAs.
struct BrushedSteelFill: View {
    var isPressed: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: AppTheme.BrushedSteel.cornerRadius, style: .continuous)
        shape
            .fill(
                LinearGradient(
                    colors: isPressed
                        ? [AppTheme.BrushedSteel.pressedTop, AppTheme.BrushedSteel.pressedBottom]
                        : [AppTheme.BrushedSteel.top, AppTheme.BrushedSteel.bottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay {
                shape
                    .strokeBorder(
                        AppTheme.BrushedSteel.stroke(for: colorScheme),
                        lineWidth: AppTheme.BrushedSteel.strokeLineWidth
                    )
            }
            .overlay {
                shape
                    .strokeBorder(
                        LinearGradient(
                            colors: [highlight, highlight.opacity(0)],
                            startPoint: .top,
                            endPoint: .center
                        ),
                        lineWidth: AppTheme.BrushedSteel.strokeLineWidth
                    )
                    .allowsHitTesting(false)
            }
            .shadow(
                color: shadowColor,
                radius: isPressed ? AppTheme.BrushedSteel.shadowPressedRadius : AppTheme.BrushedSteel.shadowRadius,
                y: isPressed ? AppTheme.BrushedSteel.shadowPressedY : AppTheme.BrushedSteel.shadowY
            )
    }

    private var highlight: SwiftUI.Color {
        SwiftUI.Color.white.opacity(
            colorScheme == .dark ? AppTheme.BrushedSteel.darkHighlightOpacity : AppTheme.BrushedSteel.lightHighlightOpacity
        )
    }

    private var shadowColor: SwiftUI.Color {
        SwiftUI.Color.black.opacity(
            colorScheme == .dark ? AppTheme.BrushedSteel.darkShadowOpacity : AppTheme.BrushedSteel.lightShadowOpacity
        )
    }
}

struct BrushedSteelButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed && isEnabled
        configuration.label
            .background {
                BrushedSteelFill(isPressed: pressed)
            }
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.BrushedSteel.cornerRadius, style: .continuous))
            .scaleEffect(pressed && !reduceMotion ? AppTheme.SoftEnamel.pressedScale : 1)
            .animation(AppTheme.Motion.press, value: pressed)
    }
}

struct SoftEnamelTextButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(AppTheme.Motion.press, value: configuration.isPressed)
    }
}

enum HairlineGhostShape: Equatable {
    case rounded(CGFloat)
    case capsule

    static let standard = HairlineGhostShape.rounded(AppTheme.HairlineGhost.cornerRadius)
}

enum HairlineGhostSize: Equatable {
    case standard
    case compact

    var iconPointSize: CGFloat {
        switch self {
        case .standard: return 15
        case .compact: return 12
        }
    }

    var labelFont: Font {
        switch self {
        case .standard: return AppTheme.Typography.hairlineGhost
        case .compact: return AppTheme.Typography.hairlineGhostCompact
        }
    }

    var iconLabelSpacing: CGFloat {
        switch self {
        case .standard: return AppTheme.Space.xs
        case .compact: return 5
        }
    }
}

/// Bare icon + Inter Medium label for Hairline Ghost secondary buttons.
struct HairlineGhostLabel: View {
    var content: SoftEnamelContent
    var size: HairlineGhostSize = .standard
    var isLoading: Bool = false
    var ink: Color? = nil

    var body: some View {
        ZStack {
            labelBody
                .opacity(isLoading ? 0 : 1)
            if isLoading {
                ProgressView()
                    .tint(ink ?? AppTheme.Color.hairlineGhostLabel)
            }
        }
        .foregroundStyle(ink ?? AppTheme.Color.hairlineGhostLabel)
        .accessibilityHidden(isLoading)
    }

    @ViewBuilder
    private var labelBody: some View {
        switch content {
        case .text(let title):
            Text(title)
                .font(size.labelFont)
                .tracking(AppTheme.Tracking.tight)
                .lineLimit(1)
        case .icon(let systemImage):
            Image(systemName: systemImage)
                .font(.system(size: size.iconPointSize, weight: .medium))
                .offset(SoftEnamelGlyph.opticalOffset(for: systemImage))
                .accessibilityHidden(true)
        case .iconAndText(let systemImage, let title):
            HStack(spacing: size.iconLabelSpacing) {
                Image(systemName: systemImage)
                    .font(.system(size: size.iconPointSize, weight: .medium))
                    .offset(SoftEnamelGlyph.opticalOffset(for: systemImage))
                    .accessibilityHidden(true)
                Text(title)
                    .font(size.labelFont)
                    .tracking(AppTheme.Tracking.tight)
                    .lineLimit(1)
            }
        }
    }
}

struct HairlineGhostFill: View {
    var shape: HairlineGhostShape
    var isPressed: Bool
    /// When set, fill and stroke follow this ink instead of Light / Dark appearance.
    var ink: Color? = nil
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        switch shape {
        case .rounded(let radius):
            ghost(RoundedRectangle(cornerRadius: radius, style: .continuous))
        case .capsule:
            ghost(Capsule(style: .continuous))
        }
    }

    private func ghost<S: InsettableShape>(_ shape: S) -> some View {
        shape
            .fill(fillColor)
            .overlay {
                shape
                    .strokeBorder(strokeColor, lineWidth: AppTheme.HairlineGhost.strokeWidth)
                    .allowsHitTesting(false)
            }
    }

    private var fillColor: Color {
        if let ink {
            return AppTheme.HairlineGhost.fill(ink: ink, pressed: isPressed)
        }
        return AppTheme.HairlineGhost.fill(for: colorScheme, pressed: isPressed)
    }

    private var strokeColor: Color {
        if let ink {
            return AppTheme.HairlineGhost.stroke(ink: ink)
        }
        return AppTheme.HairlineGhost.stroke(for: colorScheme)
    }
}

/// Canonical secondary button chrome: near-transparent fill, 1 pt hairline,
/// no bevel, no shadow, and a quiet opacity press with no bounce.
struct HairlineGhostButtonStyle: ButtonStyle {
    var shape: HairlineGhostShape = .standard
    var expandsHitTarget: Bool = false
    var ink: Color? = nil
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed && isEnabled
        configuration.label
            .background {
                HairlineGhostFill(shape: shape, isPressed: pressed, ink: ink)
            }
            .frame(
                minWidth: expandsHitTarget ? AppTheme.TapTarget.minimum : nil,
                minHeight: expandsHitTarget ? AppTheme.TapTarget.minimum : nil
            )
            .contentShape(Rectangle())
            .opacity(pressed ? AppTheme.HairlineGhost.pressedOpacity : 1)
            .animation(AppTheme.Motion.quick, value: pressed)
    }
}

struct PrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    var accessibilityID: String?
    var isEnabled: Bool = true
    var isLoading: Bool = false
    var action: () -> Void

    var body: some View {
        Button {
            guard isEnabled, !isLoading else { return }
            Haptics.mediumImpact()
            action()
        } label: {
            SoftEnamelLabel(
                content: content,
                size: .primary,
                kind: .emerald,
                isLoading: isLoading
            )
            .padding(.horizontal, Tokens.Layout.buttonHorizontalPadding)
            .frame(maxWidth: .infinity, minHeight: Tokens.TapTarget.button)
        }
        .buttonStyle(SoftEnamelButtonStyle(kind: .emerald, shape: .roundedRect(Tokens.Radius.md)))
        .disabled(!isEnabled || isLoading)
        .opacity(isEnabled && !isLoading ? 1 : AppTheme.SoftEnamel.disabledOpacity)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(accessibilityID ?? title)
        .accessibilityValue(isLoading ? "Loading" : "")
    }

    private var content: SoftEnamelContent {
        if let systemImage {
            return .iconAndText(icon: systemImage, title: title)
        }
        return .text(title)
    }
}

struct SecondaryButton: View {
    let title: String
    var systemImage: String? = nil
    var accessibilityID: String?
    var isEnabled: Bool = true
    var isLoading: Bool = false
    var isDestructive: Bool = false
    var minHeight: CGFloat = Tokens.TapTarget.button
    var action: () -> Void

    var body: some View {
        if isDestructive {
            TertiaryDestructiveButton(
                title: title,
                systemImage: systemImage ?? "trash",
                accessibilityID: accessibilityID,
                isEnabled: isEnabled,
                action: action
            )
        } else {
            Button {
                guard isEnabled, !isLoading else { return }
                Haptics.lightImpact()
                action()
            } label: {
                HairlineGhostLabel(
                    content: content,
                    size: .standard,
                    isLoading: isLoading
                )
                .padding(.horizontal, Tokens.Layout.buttonHorizontalPadding)
                .frame(maxWidth: .infinity, minHeight: minHeight)
            }
            .buttonStyle(HairlineGhostButtonStyle(shape: .standard))
            .disabled(!isEnabled || isLoading)
            .opacity(isEnabled && !isLoading ? 1 : AppTheme.SoftEnamel.disabledOpacity)
            .accessibilityIdentifier(accessibilityID ?? title)
            .accessibilityValue(isLoading ? "Loading" : "")
        }
    }

    private var content: SoftEnamelContent {
        if let systemImage {
            return .iconAndText(icon: systemImage, title: title)
        }
        return .text(title)
    }
}

/// Borderless muted-red tertiary action. Used under secondary rows for remove / delete.
struct TertiaryDestructiveButton: View {
    let title: String
    var systemImage: String = "trash"
    var accessibilityID: String?
    var isEnabled: Bool = true
    var action: () -> Void

    var body: some View {
        Button {
            guard isEnabled else { return }
            Haptics.lightImpact()
            action()
        } label: {
            HStack(spacing: AppTheme.Space.xs) {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .medium))
                    .offset(SoftEnamelGlyph.opticalOffset(for: systemImage))
                    .accessibilityHidden(true)
                Text(title)
                    .font(AppTheme.Typography.hairlineGhost)
                    .tracking(AppTheme.Tracking.tight)
                    .lineLimit(1)
            }
            .foregroundStyle(AppTheme.Color.negative)
            .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(SoftEnamelTextButtonStyle())
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : AppTheme.SoftEnamel.disabledOpacity)
        .accessibilityIdentifier(accessibilityID ?? title)
    }
}

struct TextLinkButton: View {
    let title: String
    var accessibilityID: String?
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.lightImpact()
            action()
        } label: {
            Text(title)
                .font(Tokens.Typography.callout)
                .foregroundStyle(Tokens.Color.accent)
                .frame(minHeight: Tokens.TapTarget.minimum)
        }
        .buttonStyle(SoftEnamelTextButtonStyle())
        .accessibilityIdentifier(accessibilityID ?? title)
    }
}

struct CircularIconButton: View {
    let systemImage: String
    var kind: SoftEnamelKind = .porcelain
    var diameter: CGFloat = AppTheme.TapTarget.minimum
    var accessibilityID: String
    var accessibilityLabel: String
    var isEnabled: Bool = true
    /// Filled enamel is reserved for the Messages send control. Every other
    /// icon-only button draws a bare glyph with no circular well.
    var filled: Bool = false
    var action: () -> Void

    var body: some View {
        Button {
            guard isEnabled else { return }
            Haptics.lightImpact()
            action()
        } label: {
            if filled {
                SoftEnamelLabel(content: .icon(systemImage), size: .circular, kind: kind)
                    .frame(width: diameter, height: diameter)
                    .frame(minWidth: AppTheme.TapTarget.minimum, minHeight: AppTheme.TapTarget.minimum)
                    .contentShape(Circle())
            } else {
                Image(systemName: systemImage)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(kind == .porcelainDestructive ? AppTheme.Color.enamelDestructive : AppTheme.Color.textPrimary)
                    .offset(SoftEnamelGlyph.opticalOffset(for: systemImage))
                    .frame(width: max(diameter, AppTheme.TapTarget.minimum), height: max(diameter, AppTheme.TapTarget.minimum))
                    .contentShape(Rectangle())
            }
        }
        .buttonStyle(CircularIconButtonStyle(kind: kind, filled: filled))
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : AppTheme.SoftEnamel.disabledOpacity)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier(accessibilityID)
    }
}

private struct CircularIconButtonStyle: ButtonStyle {
    var kind: SoftEnamelKind
    var filled: Bool

    @ViewBuilder
    func makeBody(configuration: Configuration) -> some View {
        if filled {
            SoftEnamelButtonStyle(kind: kind, shape: .circle).makeBody(configuration: configuration)
        } else {
            SoftEnamelTextButtonStyle().makeBody(configuration: configuration)
        }
    }
}

/// iOS 26 overwrites child accessibility identifiers when a parent `Group`,
/// `VStack`, `ZStack`, or `ScrollView` also carries an identifier. Stage and
/// container markers always live on this 1×1 sibling instead.
struct AccessibilityStageMarker: View {
    var identifier: String

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityIdentifier(identifier)
    }
}

/// Bare header icon with a 44 pt hit target and no circular well.
struct BareHeaderIconButton: View {
    let systemImage: String
    var accessibilityID: String
    var accessibilityLabel: String
    var foreground: Color = AppTheme.Color.textPrimary
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.lightImpact()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(foreground)
                .offset(SoftEnamelGlyph.opticalOffset(for: systemImage))
                .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(SoftEnamelTextButtonStyle())
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier(accessibilityID)
    }
}

struct CloseIconButton: View {
    var accessibilityID: String
    var accessibilityLabel: String = "Close"
    var foreground: Color = AppTheme.Color.textPrimary
    var action: () -> Void

    var body: some View {
        BareHeaderIconButton(
            systemImage: "xmark",
            accessibilityID: accessibilityID,
            accessibilityLabel: accessibilityLabel,
            foreground: foreground,
            action: action
        )
    }
}

struct CompactHeaderPillButton: View {
    var title: String?
    var systemImage: String?
    var accessibilityID: String
    var accessibilityLabel: String
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.mediumImpact()
            action()
        } label: {
            SoftEnamelLabel(content: content, size: .compactPill, kind: .emerald)
                .padding(.horizontal, title == nil ? 0 : AppTheme.Layout.headerPillHorizontalPadding)
                .frame(
                    minWidth: AppTheme.TapTarget.minimum,
                    minHeight: AppTheme.Layout.headerPillHeight
                )
        }
        .buttonStyle(SoftEnamelButtonStyle(kind: .emerald, shape: .capsule, expandsHitTarget: true))
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier(accessibilityID)
    }

    private var content: SoftEnamelContent {
        if let systemImage, let title {
            return .iconAndText(icon: systemImage, title: title)
        }
        if let title {
            return .text(title)
        }
        return .icon(systemImage ?? "plus")
    }
}

struct IconActionButton: View {
    let title: String
    let systemImage: String
    var accessibilityID: String
    var accessibilityLabel: String? = nil
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.lightImpact()
            action()
        } label: {
            HairlineGhostLabel(
                content: .iconAndText(icon: systemImage, title: title),
                size: .compact
            )
            .padding(.horizontal, AppTheme.Space.sm)
            .frame(minHeight: AppTheme.TapTarget.minimum)
        }
        .buttonStyle(HairlineGhostButtonStyle(shape: .capsule, expandsHitTarget: true))
        .accessibilityLabel(accessibilityLabel ?? title)
        .accessibilityIdentifier(accessibilityID)
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(Tokens.Space.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .tactileCard()
    }
}

struct HairlineDivider: View {
    var body: some View {
        Rectangle()
            .fill(Tokens.Color.stroke)
            .frame(height: Tokens.Stroke.hairline)
    }
}

/// Keep grouped-row identifiers on the row itself. Defaulting every row to its
/// title, or wrapping a parent stack, steals identifiers from child buttons.
private struct GroupedRowAccessibilityModifier: ViewModifier {
    var accessibilityID: String?

    func body(content: Content) -> some View {
        if let accessibilityID {
            content
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(accessibilityID)
        } else {
            content
        }
    }
}

struct GroupedSection<Content: View>: View {
    var title: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            if let title {
                Text(title)
                    .font(AppTheme.Typography.captionEmphasis)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .padding(.horizontal, AppTheme.Space.md)
            }
            VStack(spacing: 0) {
                content
            }
            .tactileCard()
            .padding(.horizontal, AppTheme.Space.md)
        }
    }
}

struct GroupedRow<Trailing: View>: View {
    let title: String
    var subtitle: String?
    var systemImage: String? = nil
    var leadingAccessory: AnyView? = nil
    var titleColor: Color = AppTheme.Color.textPrimary
    var showsDivider: Bool = true
    var accessibilityID: String?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: AppTheme.Space.sm) {
                if let leadingAccessory {
                    leadingAccessory
                        .frame(width: 28, height: 28)
                        .accessibilityHidden(true)
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppTheme.Color.accent)
                        .frame(width: 28, height: 28)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(titleColor)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: AppTheme.Space.sm)
                trailing
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.sm)
            .frame(minHeight: AppTheme.TapTarget.minimum)
            .contentShape(Rectangle())
            .modifier(GroupedRowAccessibilityModifier(accessibilityID: accessibilityID))

            if showsDivider {
                HairlineDivider()
                    .padding(.leading, (systemImage == nil && leadingAccessory == nil) ? AppTheme.Space.md : 52)
            }
        }
    }
}

extension GroupedRow where Trailing == EmptyView {
    init(
        title: String,
        subtitle: String? = nil,
        systemImage: String? = nil,
        leadingAccessory: AnyView? = nil,
        titleColor: Color = AppTheme.Color.textPrimary,
        showsDivider: Bool = true,
        accessibilityID: String? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.leadingAccessory = leadingAccessory
        self.titleColor = titleColor
        self.showsDivider = showsDivider
        self.accessibilityID = accessibilityID
        self.trailing = EmptyView()
    }
}

struct EmptyState: View {
    let title: String
    let message: String
    var actionTitle: String?
    var actionSystemImage: String? = nil
    var actionAccessibilityID: String?
    var action: (() -> Void)?
    var secondaryTitle: String?
    var secondaryAccessibilityID: String?
    var secondaryAction: (() -> Void)?

    var body: some View {
        VStack(spacing: Tokens.Space.md) {
            Spacer(minLength: Tokens.Space.lg)
            Text(title)
                .font(Tokens.Typography.title)
                .tracking(AppTheme.Tracking.title)
                .foregroundStyle(Tokens.Color.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(message)
                .font(Tokens.Typography.body)
                .foregroundStyle(Tokens.Color.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                PrimaryButton(
                    title: actionTitle,
                    systemImage: actionSystemImage,
                    accessibilityID: actionAccessibilityID ?? actionTitle,
                    action: action
                )
            }
            if let secondaryTitle, let secondaryAction {
                SecondaryButton(
                    title: secondaryTitle,
                    accessibilityID: secondaryAccessibilityID ?? secondaryTitle,
                    action: secondaryAction
                )
            }
            Spacer(minLength: Tokens.Space.lg)
        }
        .padding(.horizontal, Tokens.Space.lg)
        .padding(.vertical, Tokens.Space.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Tokens.Color.background)
        .accessibilityElement(children: .contain)
    }
}

struct SampleDataBadge: View {
    var body: some View {
        Text("Sample data")
            .font(Tokens.Typography.caption)
            .foregroundStyle(Tokens.Color.textSecondary)
            .padding(.horizontal, Tokens.Space.xs)
            .padding(.vertical, Tokens.Space.xxs)
            .background(Tokens.Color.surfaceSecondary)
            .clipShape(Capsule())
            .accessibilityLabel("Sample data")
    }
}

struct ConfidenceBadge: View {
    let confidence: Double

    var body: some View {
        Text("\(Int((confidence * 100).rounded()))% match")
            .font(Tokens.Typography.caption.monospacedDigit())
            .foregroundStyle(Tokens.Color.textPrimary)
            .padding(.horizontal, Tokens.Space.xs)
            .padding(.vertical, Tokens.Space.xxs)
            .background(Tokens.Color.accentMuted)
            .clipShape(Capsule())
            .accessibilityLabel("Confidence \(Int((confidence * 100).rounded())) percent")
    }
}

struct MoneyText: View {
    let cents: Int
    var font: Font = Tokens.Typography.money
    var signed: Bool = false

    var body: some View {
        Text(signed ? CurrencyMath.formatSignedUSD(cents: cents) : CurrencyMath.formatUSD(cents: cents))
            .font(font)
            .monospacedDigit()
            .tracking(Tokens.Tracking.numeric)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .foregroundStyle(signed ? (cents >= 0 ? Tokens.Color.positive : Tokens.Color.negative) : Tokens.Color.textPrimary)
    }
}

struct GainLossPill: View {
    let cents: Int
    var tenthsOfPercent: Int?

    var body: some View {
        HStack(spacing: Tokens.Space.xxs) {
            Text(CurrencyMath.formatSignedUSD(cents: cents))
            if let tenthsOfPercent {
                Text(CurrencyMath.formatPercent(tenthsOfPercent: tenthsOfPercent))
            }
        }
        .font(Tokens.Typography.mono(size: 12, weight: .medium))
        .monospacedDigit()
        .tracking(Tokens.Tracking.numeric)
        .foregroundStyle(cents >= 0 ? Tokens.Color.positive : Tokens.Color.negative)
        .padding(.horizontal, Tokens.Space.xs)
        .padding(.vertical, Tokens.Space.xxs)
        .background((cents >= 0 ? Tokens.Color.positive : Tokens.Color.negative).opacity(0.12))
        .clipShape(Capsule())
        .accessibilityLabel(accessibilityCopy)
    }

    private var accessibilityCopy: String {
        var parts = [CurrencyMath.formatSignedUSD(cents: cents)]
        if let tenthsOfPercent {
            parts.append(CurrencyMath.formatPercent(tenthsOfPercent: tenthsOfPercent))
        }
        return parts.joined(separator: ", ")
    }
}

struct SpecBadge: View {
    let title: String
    let isOn: Bool?

    var body: some View {
        Text(label)
            .font(Tokens.Typography.caption)
            .foregroundStyle(isOn == true ? Tokens.Color.textPrimary : Tokens.Color.textSecondary)
            .padding(.horizontal, Tokens.Space.xs)
            .padding(.vertical, Tokens.Space.xxs)
            .background(Tokens.Color.surfaceSecondary)
            .clipShape(Capsule())
    }

    private var label: String {
        switch isOn {
        case .some(true): return title
        case .some(false): return "No \(title.lowercased())"
        case .none: return "\(title) unknown"
        }
    }
}

struct ProgressTrack: View {
    let progress: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Tokens.Color.stroke)
                Capsule()
                    .fill(Tokens.Color.accent)
                    .frame(width: progress <= 0 ? 0 : max(8, proxy.size.width * min(max(progress, 0), 1)))
            }
        }
        .frame(height: 4)
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int((progress * 100).rounded())) percent")
    }
}

struct ScreenBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Tokens.Color.background.ignoresSafeArea())
    }
}

struct TabBarClearance: ViewModifier {
    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Rectangle()
                    .fill(Color.clear)
                    .frame(maxWidth: .infinity)
                    .frame(height: Tokens.Layout.tabBarClearance)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}

struct TactileCardModifier: ViewModifier {
    var cornerRadius: CGFloat = AppTheme.Radius.md
    var isSelected: Bool = false
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(AppTheme.Color.surface)
            .clipShape(shape)
            .overlay(alignment: .bottom) {
                shape
                    .stroke(lipColor, lineWidth: 1.25)
                    .mask(
                        LinearGradient(
                            colors: [.clear, .black],
                            startPoint: .center,
                            endPoint: .bottom
                        )
                    )
                    .allowsHitTesting(false)
            }
            .overlay {
                if isSelected {
                    shape.stroke(AppTheme.Color.accent, lineWidth: 2)
                }
            }
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.42 : 0.08),
                radius: colorScheme == .dark ? 10 : 8,
                y: 3
            )
    }

    private var lipColor: Color {
        colorScheme == .dark
            ? Color.black.opacity(0.55)
            : Color.black.opacity(0.08)
    }
}

struct TactileOptionModifier: ViewModifier {
    var isSelected: Bool

    func body(content: Content) -> some View {
        content.modifier(TactileCardModifier(isSelected: isSelected))
    }
}

struct PaywallPlanSurfaceModifier: ViewModifier {
    var isSelected: Bool
    var isAnchor: Bool
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
        content
            .background(fill)
            .clipShape(shape)
            .overlay(alignment: .bottom) {
                shape
                    .stroke(lipColor, lineWidth: 1.25)
                    .mask(
                        LinearGradient(
                            colors: [.clear, .black],
                            startPoint: .center,
                            endPoint: .bottom
                        )
                    )
                    .allowsHitTesting(false)
            }
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.42 : 0.08),
                radius: colorScheme == .dark ? 10 : 8,
                y: 3
            )
    }

    private var fill: Color {
        if isSelected {
            return AppTheme.Color.accentMuted
        }
        if isAnchor {
            return AppTheme.Color.surfaceSecondary
        }
        return AppTheme.Color.surface
    }

    private var lipColor: Color {
        colorScheme == .dark
            ? Color.black.opacity(0.55)
            : Color.black.opacity(0.08)
    }
}

struct TabScreenHeader: View {
    let title: String
    var accessibilityID: String
    var actionTitle: String? = nil
    var actionSystemImage: String? = nil
    var actionAccessibilityID: String? = nil
    var actionAccessibilityLabel: String? = nil
    var action: (() -> Void)? = nil
    var leadingTitle: String? = nil
    var leadingSystemImage: String? = nil
    var leadingAccessibilityID: String? = nil
    var leadingAction: (() -> Void)? = nil
    var secondaryTitle: String? = nil
    var trailingIconSystemImage: String? = nil
    var trailingIconAccessibilityID: String? = nil
    var trailingIconAccessibilityLabel: String? = nil
    var trailingIconShowsBadge: Bool = false
    var trailingIconAction: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .center, spacing: AppTheme.Space.sm) {
            if let leadingAction {
                if let leadingSystemImage {
                    CircularIconButton(
                        systemImage: leadingSystemImage,
                        accessibilityID: leadingAccessibilityID ?? leadingTitle ?? "header-leading",
                        accessibilityLabel: leadingTitle ?? "Back",
                        action: leadingAction
                    )
                } else {
                    Button(action: leadingAction) {
                        Text(leadingTitle ?? "Back")
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(AppTheme.Color.accent)
                            .frame(minWidth: AppTheme.TapTarget.minimum, minHeight: AppTheme.TapTarget.minimum)
                    }
                    .buttonStyle(SoftEnamelTextButtonStyle())
                    .accessibilityLabel(leadingTitle ?? "Back")
                    .accessibilityIdentifier(leadingAccessibilityID ?? leadingTitle ?? "header-leading")
                }
            }

            Group {
                if let secondaryTitle {
                    HStack(spacing: 6) {
                        Text(title)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                        Text(secondaryTitle)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(title) \(secondaryTitle)")
                } else {
                    Text(title)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                }
            }
            .font(AppTheme.Typography.title)
            .tracking(AppTheme.Tracking.title)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier(accessibilityID)

            Spacer(minLength: AppTheme.Space.sm)

            if let trailingIconAction, let trailingIconSystemImage {
                ZStack(alignment: .topTrailing) {
                    CircularIconButton(
                        systemImage: trailingIconSystemImage,
                        kind: .porcelainNeutral,
                        accessibilityID: trailingIconAccessibilityID ?? "header-trailing-icon",
                        accessibilityLabel: trailingIconAccessibilityLabel ?? "Messages",
                        action: trailingIconAction
                    )
                    if trailingIconShowsBadge {
                        UnreadBadgeDot()
                            .offset(x: -8, y: 8)
                    }
                }
            }

            if let action {
                CompactHeaderPillButton(
                    title: actionTitle,
                    systemImage: actionSystemImage,
                    accessibilityID: actionAccessibilityID ?? actionTitle ?? "header-action",
                    accessibilityLabel: actionAccessibilityLabel ?? actionTitle ?? "Action",
                    action: action
                )
            }
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.top, AppTheme.Space.xs)
        .padding(.bottom, AppTheme.Space.xs)
    }
}

extension View {
    func watchScreenBackground() -> some View {
        modifier(ScreenBackground())
    }

    func watchTabBarClearance() -> some View {
        modifier(TabBarClearance())
    }

    /// Permanent TimeBox rule: scroll views never show a visible indicator.
    func watchHiddenScrollIndicators() -> some View {
        scrollIndicators(.hidden)
    }

    func watchHeadlineTracking() -> some View {
        tracking(AppTheme.Tracking.headline)
    }

    func watchTitleTracking() -> some View {
        tracking(AppTheme.Tracking.title)
    }

    func watchNumericTracking() -> some View {
        tracking(AppTheme.Tracking.numeric)
    }

    func tactileCard(
        cornerRadius: CGFloat = AppTheme.Radius.md,
        isSelected: Bool = false
    ) -> some View {
        modifier(TactileCardModifier(cornerRadius: cornerRadius, isSelected: isSelected))
    }

    func tactileOption(isSelected: Bool) -> some View {
        modifier(TactileOptionModifier(isSelected: isSelected))
    }

    /// Paywall plans stay borderless. Annual selection uses a recessed emerald
    /// wash; Monthly stays a quiet secondary anchor.
    func paywallPlanSurface(isSelected: Bool, isAnchor: Bool) -> some View {
        modifier(PaywallPlanSurfaceModifier(isSelected: isSelected, isAnchor: isAnchor))
    }

    func watchInputField(cornerRadius: CGFloat = AppTheme.Radius.sm) -> some View {
        modifier(WatchInputFieldModifier(cornerRadius: cornerRadius, isCapsule: false))
    }

    func watchSearchField() -> some View {
        modifier(WatchInputFieldModifier(cornerRadius: AppTheme.Radius.pill, isCapsule: true))
    }
}

/// Read-only identity or value row used on Confirm Watch.
struct WatchDisplayFact: View {
    let title: String
    let value: String
    var monospaced: Bool = false
    var accessibilityID: String

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
            Text(title)
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.Color.textSecondary)
            Text(value.isEmpty ? "—" : value)
                .font(monospaced ? AppTheme.Typography.mono(size: 17, weight: .medium) : AppTheme.Typography.body)
                .tracking(monospaced ? AppTheme.Tracking.numeric : 0)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier(accessibilityID)
        }
    }
}

struct WatchNotesEditor: View {
    @Binding var text: String
    var accessibilityID: String
    var minHeight: CGFloat = 96

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.xxs) {
            Text("Notes")
                .font(Tokens.Typography.caption)
                .foregroundStyle(Tokens.Color.textSecondary)
            TextEditor(text: $text)
                .font(Tokens.Typography.body)
                .scrollContentBackground(.hidden)
                .frame(minHeight: minHeight)
                .padding(Tokens.Space.xs)
                .watchInputField()
                .accessibilityIdentifier(accessibilityID)
        }
    }
}

struct WatchInputFieldModifier: ViewModifier {
    var cornerRadius: CGFloat
    var isCapsule: Bool
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background(AppTheme.Color.inputSurface)
            .clipShape(shape)
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.38 : 0.08),
                radius: AppTheme.Layout.inputShadowRadius,
                y: AppTheme.Layout.inputShadowY
            )
    }

    private var shape: AnyShape {
        if isCapsule {
            AnyShape(Capsule(style: .continuous))
        } else {
            AnyShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }
}

struct LabeledField: View {
    let title: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var accessibilityID: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.xxs) {
            Text(title)
                .font(Tokens.Typography.caption)
                .foregroundStyle(Tokens.Color.textSecondary)
            TextField(title, text: $text)
                .font(Tokens.Typography.body)
                .keyboardType(keyboard)
                .padding(.horizontal, Tokens.Space.sm)
                .frame(minHeight: Tokens.TapTarget.minimum)
                .watchInputField()
                .accessibilityIdentifier(accessibilityID ?? title)
        }
    }
}
