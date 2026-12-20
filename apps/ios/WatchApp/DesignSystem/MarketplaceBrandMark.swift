import SwiftUI

/// Uniform 28–30 pt marketplace marks for onboarding buy-location rows.
/// Marks stay borderless so they sit on the option row without a nested box.
struct MarketplaceBrandMark: View {
    let brand: MarketplaceBrand
    var size: CGFloat = 29

    var body: some View {
        ZStack {
            mark
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var mark: some View {
        switch brand {
        case .chrono24:
            chrono24
        case .bezel:
            bezel
        case .grailzee:
            letterBadge("G", fill: Color(red: 0.12, green: 0.12, blue: 0.14), ink: .white)
        case .ebay:
            ebay
        case .the1916Company:
            letterBadge("16", fill: Color(red: 0.10, green: 0.16, blue: 0.28), ink: Color(red: 0.86, green: 0.74, blue: 0.42))
        case .authorizedDealer:
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: size * 0.78, weight: .semibold))
                .foregroundStyle(AppTheme.Color.accent)
        case .whatnot:
            letterBadge("W", fill: Color(red: 0.98, green: 0.82, blue: 0.12), ink: Color(red: 0.12, green: 0.12, blue: 0.12))
        case .redditWatchExchange:
            reddit
        }
    }

    private var chrono24: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.07, green: 0.18, blue: 0.38))
            Circle()
                .stroke(Color.white.opacity(0.9), lineWidth: 1.4)
                .padding(5)
            Capsule()
                .fill(Color.white)
                .frame(width: 1.6, height: size * 0.28)
                .offset(y: -size * 0.06)
            Capsule()
                .fill(Color.white)
                .frame(width: size * 0.22, height: 1.6)
                .offset(x: size * 0.08)
        }
    }

    private var bezel: some View {
        ZStack {
            Circle()
                .stroke(AppTheme.Color.accent, lineWidth: 3.2)
            Circle()
                .fill(AppTheme.Color.accent)
                .frame(width: size * 0.28, height: size * 0.28)
        }
        .padding(2)
    }

    private var ebay: some View {
        HStack(spacing: 0) {
            Text("e")
                .foregroundStyle(Color(red: 0.90, green: 0.18, blue: 0.18))
            Text("b")
                .foregroundStyle(Color(red: 0.00, green: 0.39, blue: 0.80))
            Text("a")
                .foregroundStyle(Color(red: 0.96, green: 0.69, blue: 0.10))
            Text("y")
                .foregroundStyle(Color(red: 0.53, green: 0.73, blue: 0.16))
        }
        .font(.system(size: size * 0.38, weight: .heavy, design: .rounded))
        .minimumScaleFactor(0.6)
    }

    private var reddit: some View {
        ZStack {
            Circle()
                .fill(Color(red: 1.00, green: 0.27, blue: 0.00))
            Circle()
                .fill(Color.white)
                .frame(width: size * 0.18, height: size * 0.18)
                .offset(x: -size * 0.14, y: size * 0.04)
            Circle()
                .fill(Color.white)
                .frame(width: size * 0.18, height: size * 0.18)
                .offset(x: size * 0.14, y: size * 0.04)
            Capsule()
                .fill(Color.white)
                .frame(width: size * 0.34, height: 1.6)
                .offset(y: size * 0.18)
            Circle()
                .fill(Color.white)
                .frame(width: size * 0.12, height: size * 0.12)
                .offset(x: size * 0.22, y: -size * 0.28)
            Capsule()
                .fill(Color.white)
                .frame(width: 1.5, height: size * 0.16)
                .offset(x: size * 0.10, y: -size * 0.22)
        }
    }

    private func letterBadge(_ text: String, fill: Color, ink: Color) -> some View {
        ZStack {
            Circle()
                .fill(fill)
            Text(text)
                .font(.system(size: text.count > 1 ? size * 0.34 : size * 0.46, weight: .bold, design: .rounded))
                .foregroundStyle(ink)
        }
    }
}

struct GoogleGMark: View {
    var size: CGFloat = 22

    var body: some View {
        Text("G")
            .font(.system(size: size * 0.82, weight: .bold, design: .rounded))
            .foregroundStyle(
                LinearGradient(
                    colors: [
                        Color(red: 0.26, green: 0.52, blue: 0.96),
                        Color(red: 0.20, green: 0.66, blue: 0.33),
                        Color(red: 0.98, green: 0.74, blue: 0.02),
                        Color(red: 0.92, green: 0.26, blue: 0.21)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
