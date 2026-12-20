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
        static let display = Font.system(size: 34, weight: .semibold, design: .serif)
        static let largeTitle = Font.system(.largeTitle, design: .serif).weight(.semibold)
        static let title = Font.system(.title2, design: .serif).weight(.semibold)
        static let title3 = Font.system(.title3, design: .serif).weight(.medium)
        static let headline = Font.system(.headline, design: .default)
        static let body = Font.system(.body, design: .default)
        static let callout = Font.system(.callout, design: .default)
        static let caption = Font.system(.caption, design: .default)
        static let overline = Font.system(.caption2, design: .default).weight(.semibold)
        static let mono = Font.system(.body, design: .monospaced)
        static let money = Font.system(.title, design: .serif).weight(.semibold).monospacedDigit()
        static let moneyLarge = Font.system(size: 40, weight: .semibold, design: .serif).monospacedDigit()
        static let moneyCaption = Font.system(.callout, design: .default).monospacedDigit()
    }

    enum Space {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
        static let xxxl: CGFloat = 64
    }

    enum Radius {
        static let sm: CGFloat = 6
        static let md: CGFloat = 10
        static let lg: CGFloat = 16
        static let pill: CGFloat = 999
    }

    enum Stroke {
        static let hairline: CGFloat = 1
    }

    enum Motion {
        static let quick = Animation.easeOut(duration: 0.12)
        static let standard = Animation.easeInOut(duration: 0.22)
        static let editorial = Animation.easeInOut(duration: 0.38)
    }

    enum TapTarget {
        static let minimum: CGFloat = 44
    }

    enum Layout {
        /// Extra scroll clearance so the last control sits above the floating tab bar.
        static let tabBarClearance: CGFloat = 96
    }
}
