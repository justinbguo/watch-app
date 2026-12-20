import SwiftUI
import UIKit

struct PrimaryButton: View {
    let title: String
    var accessibilityID: String?
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Tokens.Typography.headline)
                .foregroundStyle(Tokens.Color.background)
                .frame(maxWidth: .infinity, minHeight: Tokens.TapTarget.minimum)
                .background(Tokens.Color.textPrimary)
                .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(accessibilityID ?? title)
    }
}

struct SecondaryButton: View {
    let title: String
    var accessibilityID: String?
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Tokens.Typography.headline)
                .foregroundStyle(Tokens.Color.textPrimary)
                .frame(maxWidth: .infinity, minHeight: Tokens.TapTarget.minimum)
                .background(Tokens.Color.surface)
                .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                        .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
                )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityID ?? title)
    }
}

struct TextLinkButton: View {
    let title: String
    var accessibilityID: String?
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Tokens.Typography.callout)
                .foregroundStyle(Tokens.Color.textSecondary)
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
                    .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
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

struct EmptyState: View {
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: Tokens.Space.md) {
            Text(title)
                .font(Tokens.Typography.title)
                .foregroundStyle(Tokens.Color.textPrimary)
                .multilineTextAlignment(.center)
            Text(message)
                .font(Tokens.Typography.body)
                .foregroundStyle(Tokens.Color.textSecondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                PrimaryButton(title: actionTitle, action: action)
            }
        }
        .padding(Tokens.Space.lg)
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
            .foregroundStyle(signed ? (cents >= 0 ? Tokens.Color.positive : Tokens.Color.negative) : Tokens.Color.textPrimary)
    }
}

struct OverlineLabel: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(Tokens.Typography.overline)
            .tracking(1.4)
            .foregroundStyle(Tokens.Color.textSecondary)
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
                    .fill(Tokens.Color.textPrimary)
                    .frame(width: max(8, proxy.size.width * min(max(progress, 0), 1)))
            }
        }
        .frame(height: 3)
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

extension View {
    func watchScreenBackground() -> some View {
        modifier(ScreenBackground())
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
                .background(Tokens.Color.background)
                .overlay(
                    RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                        .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
                )
                .accessibilityIdentifier(accessibilityID ?? title)
        }
    }
}
