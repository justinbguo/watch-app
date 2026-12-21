import SwiftUI
import UIKit

struct TactileButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(AppTheme.Motion.press, value: configuration.isPressed)
    }
}

struct PrimaryButton: View {
    let title: String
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
            ZStack {
                Text(title)
                    .font(Tokens.Typography.headline)
                    .opacity(isLoading ? 0 : 1)
                if isLoading {
                    ProgressView()
                        .tint(Tokens.Color.buttonLabel)
                }
            }
            .foregroundStyle(Tokens.Color.buttonLabel)
            .padding(.horizontal, Tokens.Layout.buttonHorizontalPadding)
            .frame(maxWidth: .infinity, minHeight: Tokens.TapTarget.button)
            .background(Tokens.Color.buttonFill)
            .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous))
        }
        .buttonStyle(TactileButtonStyle())
        .disabled(!isEnabled || isLoading)
        .opacity(isEnabled && !isLoading ? 1 : 0.45)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(accessibilityID ?? title)
        .accessibilityValue(isLoading ? "Loading" : "")
    }
}

struct SecondaryButton: View {
    let title: String
    var systemImage: String? = nil
    var accessibilityID: String?
    var isEnabled: Bool = true
    var isLoading: Bool = false
    var action: () -> Void

    var body: some View {
        Button {
            guard isEnabled, !isLoading else { return }
            Haptics.lightImpact()
            action()
        } label: {
            ZStack {
                HStack(spacing: AppTheme.Space.xs) {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .font(.system(size: 16, weight: .semibold))
                    }
                    Text(title)
                        .font(Tokens.Typography.headline)
                }
                .opacity(isLoading ? 0 : 1)
                if isLoading {
                    ProgressView()
                        .tint(Tokens.Color.accent)
                }
            }
            .foregroundStyle(Tokens.Color.textPrimary)
            .padding(.horizontal, Tokens.Layout.buttonHorizontalPadding)
            .frame(maxWidth: .infinity, minHeight: Tokens.TapTarget.button)
            .tactileCard()
        }
        .buttonStyle(TactileButtonStyle())
        .disabled(!isEnabled || isLoading)
        .opacity(isEnabled && !isLoading ? 1 : 0.45)
        .accessibilityIdentifier(accessibilityID ?? title)
        .accessibilityValue(isLoading ? "Loading" : "")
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
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityID ?? title)
    }
}

struct CloseIconButton: View {
    var accessibilityID: String
    var accessibilityLabel: String = "Close"
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.lightImpact()
            action()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppTheme.Color.textPrimary)
                .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                .background(AppTheme.Color.surfaceSecondary)
                .clipShape(Circle())
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier(accessibilityID)
    }
}

struct IconActionButton: View {
    let title: String
    let systemImage: String
    var accessibilityID: String
    var accessibilityLabel: String? = nil
    var tint: Color = AppTheme.Color.accent
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.lightImpact()
            action()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
                    .font(AppTheme.Typography.headline)
            }
            .foregroundStyle(tint)
            .padding(.horizontal, AppTheme.Space.sm)
            .frame(minHeight: AppTheme.TapTarget.minimum)
            .background(AppTheme.Color.surface)
            .clipShape(Capsule())
        }
        .buttonStyle(TactileButtonStyle())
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
                Button(action: leadingAction) {
                    if let leadingSystemImage {
                        Image(systemName: leadingSystemImage)
                            .font(.system(size: 16, weight: .semibold))
                    } else if let leadingTitle {
                        Text(leadingTitle)
                            .font(AppTheme.Typography.callout)
                    }
                }
                .foregroundStyle(AppTheme.Color.accent)
                .frame(minWidth: AppTheme.TapTarget.minimum, minHeight: AppTheme.TapTarget.minimum)
                .accessibilityLabel(leadingTitle ?? "Back")
                .accessibilityIdentifier(leadingAccessibilityID ?? leadingTitle ?? "header-leading")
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
                Button {
                    Haptics.lightImpact()
                    trailingIconAction()
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: trailingIconSystemImage)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                        if trailingIconShowsBadge {
                            UnreadBadgeDot()
                                .offset(x: -8, y: 8)
                        }
                    }
                }
                .buttonStyle(TactileButtonStyle())
                .accessibilityLabel(trailingIconAccessibilityLabel ?? "Messages")
                .accessibilityIdentifier(trailingIconAccessibilityID ?? "header-trailing-icon")
            }

            if let action {
                Button(action: action) {
                    HStack(spacing: 6) {
                        if let actionSystemImage {
                            Image(systemName: actionSystemImage)
                                .font(.system(size: 14, weight: .semibold))
                        }
                        if let actionTitle {
                            Text(actionTitle)
                                .font(AppTheme.Typography.headline)
                        }
                    }
                    .foregroundStyle(AppTheme.Color.buttonLabel)
                    .padding(.horizontal, actionTitle == nil ? 0 : AppTheme.Space.sm)
                    .frame(
                        minWidth: AppTheme.TapTarget.minimum,
                        minHeight: 36
                    )
                    .background(AppTheme.Color.buttonFill)
                    .clipShape(Capsule())
                }
                .buttonStyle(TactileButtonStyle())
                .accessibilityLabel(actionAccessibilityLabel ?? actionTitle ?? "Action")
                .accessibilityIdentifier(actionAccessibilityID ?? actionTitle ?? "header-action")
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
                .background(Tokens.Color.surfaceSecondary)
                .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous))
                .accessibilityIdentifier(accessibilityID ?? title)
        }
    }
}
