import SwiftUI

struct PrimaryButton: View {
    let title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Tokens.Typography.headline)
                .frame(maxWidth: .infinity, minHeight: Tokens.TapTarget.minimum)
        }
        .buttonStyle(.borderedProminent)
        .tint(Tokens.Color.accent)
        .accessibilityAddTraits(.isButton)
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
                    .stroke(Tokens.Color.stroke, lineWidth: 1)
            )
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
            .padding(.horizontal, Tokens.Space.xs)
            .padding(.vertical, Tokens.Space.xxs)
            .background(Tokens.Color.accentMuted)
            .clipShape(Capsule())
            .accessibilityLabel("Sample data")
    }
}

enum CurrencyFormat {
    static func usd(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.maximumFractionDigits = 0
        return formatter.string(from: value as NSDecimalNumber) ?? "$0"
    }
}
