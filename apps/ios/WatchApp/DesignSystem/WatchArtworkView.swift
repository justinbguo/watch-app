import SwiftUI

struct WatchArtworkView: View {
    let style: WatchArtworkStyle
    var size: CGFloat = 88

    var body: some View {
        ZStack {
            Circle()
                .fill(Tokens.Color.background)
            watchFace
        }
        .frame(width: size, height: size)
        .overlay(
            Circle()
                .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
        )
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var watchFace: some View {
        switch style {
        case .submariner:
            diveWatch(bezel: Color(red: 0.08, green: 0.08, blue: 0.09), dial: Color(red: 0.07, green: 0.07, blue: 0.08), accent: Color(red: 0.82, green: 0.78, blue: 0.68))
        case .speedmaster:
            chronoWatch()
        case .blackBay:
            diveWatch(bezel: Color(red: 0.42, green: 0.10, blue: 0.12), dial: Color(red: 0.10, green: 0.10, blue: 0.11), accent: Color(red: 0.86, green: 0.82, blue: 0.74))
        case .santos:
            santosWatch()
        case .skx:
            diveWatch(bezel: Color(red: 0.12, green: 0.18, blue: 0.28), dial: Color(red: 0.08, green: 0.10, blue: 0.14), accent: Color.white)
        case .generic:
            diveWatch(bezel: Tokens.Color.stroke, dial: Tokens.Color.surface, accent: Tokens.Color.textPrimary)
        }
    }

    private func diveWatch(bezel: Color, dial: Color, accent: Color) -> some View {
        ZStack {
            Circle().fill(bezel).padding(size * 0.06)
            Circle().fill(dial).padding(size * 0.16)
            Circle()
                .stroke(accent.opacity(0.7), lineWidth: 1)
                .padding(size * 0.22)
            Capsule()
                .fill(accent)
                .frame(width: size * 0.04, height: size * 0.22)
                .offset(y: -size * 0.08)
            Capsule()
                .fill(accent.opacity(0.85))
                .frame(width: size * 0.03, height: size * 0.16)
                .rotationEffect(.degrees(58))
                .offset(x: size * 0.05, y: size * 0.02)
        }
    }

    private func chronoWatch() -> some View {
        ZStack {
            Circle().fill(Color(red: 0.12, green: 0.12, blue: 0.13)).padding(size * 0.06)
            Circle().fill(Color(red: 0.08, green: 0.08, blue: 0.09)).padding(size * 0.16)
            HStack(spacing: size * 0.08) {
                Circle().stroke(Color.white.opacity(0.55), lineWidth: 1).frame(width: size * 0.16)
                Circle().stroke(Color.white.opacity(0.55), lineWidth: 1).frame(width: size * 0.16)
            }
            .offset(y: size * 0.08)
            Capsule()
                .fill(Color.white.opacity(0.9))
                .frame(width: size * 0.035, height: size * 0.2)
                .offset(y: -size * 0.06)
        }
    }

    private func santosWatch() -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.12, style: .continuous)
                .fill(Color(red: 0.78, green: 0.74, blue: 0.66))
                .padding(size * 0.12)
            RoundedRectangle(cornerRadius: size * 0.08, style: .continuous)
                .fill(Color(red: 0.96, green: 0.94, blue: 0.90))
                .padding(size * 0.22)
            Capsule()
                .fill(Color(red: 0.18, green: 0.16, blue: 0.14))
                .frame(width: size * 0.03, height: size * 0.18)
                .offset(y: -size * 0.04)
        }
    }
}

enum WatchArtworkStyle: String, Codable, Hashable {
    case submariner
    case speedmaster
    case blackBay
    case santos
    case skx
    case generic
}
