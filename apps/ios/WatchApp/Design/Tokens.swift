import SwiftUI

enum Tokens {
    enum Color {
        static let background = SwiftUI.Color("Background")
        static let surface = SwiftUI.Color("Surface")
        static let textPrimary = SwiftUI.Color("TextPrimary")
        static let textSecondary = SwiftUI.Color("TextSecondary")
        static let accent = SwiftUI.Color("Accent")
        static let accentMuted = SwiftUI.Color("AccentMuted")
        static let positive = SwiftUI.Color("Positive")
        static let negative = SwiftUI.Color("Negative")
        static let stroke = SwiftUI.Color("Stroke")
    }

    enum Typography {
        static let largeTitle = Font.system(.largeTitle, design: .serif).weight(.semibold)
        static let title = Font.system(.title2, design: .serif).weight(.semibold)
        static let headline = Font.system(.headline, design: .default)
        static let body = Font.system(.body, design: .default)
        static let callout = Font.system(.callout, design: .default)
        static let caption = Font.system(.caption, design: .default)
        static let mono = Font.system(.body, design: .monospaced)
    }

    enum Space {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
    }

    enum Radius {
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 20
        static let pill: CGFloat = 999
    }

    enum Motion {
        static let quick = Animation.easeOut(duration: 0.12)
        static let standard = Animation.easeInOut(duration: 0.22)
    }

    enum TapTarget {
        static let minimum: CGFloat = 44
    }
}
