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
                Text(title)
                    .font(Tokens.Typography.headline)
                    .opacity(isLoading ? 0 : 1)
                if isLoading {
                    ProgressView()
                        .tint(Tokens.Color.accent)
                }
            }
            .foregroundStyle(Tokens.Color.textPrimary)
            .padding(.horizontal, Tokens.Layout.buttonHorizontalPadding)
            .frame(maxWidth: .infinity, minHeight: Tokens.TapTarget.button)
            .background(Tokens.Color.surface)
            .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous)
                    .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
            )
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

struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(Tokens.Space.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Tokens.Color.surface)
            .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous)
                    .stroke(Tokens.Color.hairline, lineWidth: Tokens.Stroke.hairline)
            )
    }
}

struct HairlineDivider: View {
    var body: some View {
        Rectangle()
            .fill(Tokens.Color.stroke)
            .frame(height: Tokens.Stroke.hairline)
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
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .padding(.horizontal, AppTheme.Space.md)
            }
            VStack(spacing: 0) {
                content
            }
            .background(AppTheme.Color.surface)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
            .padding(.horizontal, AppTheme.Space.md)
        }
    }
}

struct GroupedRow<Trailing: View>: View {
    let title: String
    var subtitle: String?
    var systemImage: String? = nil
    var titleColor: Color = AppTheme.Color.textPrimary
    var showsDivider: Bool = true
    var accessibilityID: String?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: AppTheme.Space.sm) {
                if let systemImage {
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
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(accessibilityID ?? title)

            if showsDivider {
                HairlineDivider()
                    .padding(.leading, systemImage == nil ? AppTheme.Space.md : 52)
            }
        }
    }
}

extension GroupedRow where Trailing == EmptyView {
    init(
        title: String,
        subtitle: String? = nil,
        systemImage: String? = nil,
        titleColor: Color = AppTheme.Color.textPrimary,
        showsDivider: Bool = true,
        accessibilityID: String? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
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
            .overlay(
                Capsule()
                    .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
            )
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
            .overlay(
                Capsule()
                    .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
            )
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
                Color.clear.frame(height: Tokens.Layout.tabBarClearance)
            }
    }
}

struct TabScreenHeader: View {
    let title: String
    var accessibilityID: String
    var actionTitle: String? = nil
    var actionAccessibilityID: String? = nil
    var actionAccessibilityLabel: String? = nil
    var action: (() -> Void)? = nil
    var leadingTitle: String? = nil
    var leadingAccessibilityID: String? = nil
    var leadingAction: (() -> Void)? = nil
    var secondaryTitle: String? = nil

    var body: some View {
        HStack(alignment: .center, spacing: AppTheme.Space.sm) {
            if let leadingTitle, let leadingAction {
                Button(leadingTitle, action: leadingAction)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.accent)
                    .frame(minHeight: AppTheme.TapTarget.minimum)
                    .accessibilityIdentifier(leadingAccessibilityID ?? leadingTitle)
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
            .tracking(AppTheme.Tracking.headline)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier(accessibilityID)

            Spacer(minLength: AppTheme.Space.sm)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(AppTheme.Typography.headline)
                    .foregroundStyle(AppTheme.Color.accent)
                    .frame(minHeight: AppTheme.TapTarget.minimum)
                    .accessibilityLabel(actionAccessibilityLabel ?? actionTitle)
                    .accessibilityIdentifier(actionAccessibilityID ?? actionTitle)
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

    func watchNumericTracking() -> some View {
        tracking(AppTheme.Tracking.numeric)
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
                .overlay(
                    RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                        .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
                )
                .accessibilityIdentifier(accessibilityID ?? title)
        }
    }
}
