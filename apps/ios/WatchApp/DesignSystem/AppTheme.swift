import SwiftUI
import UIKit

/// Adaptive design-system source of truth. Color tokens follow the system
/// Light / Dark appearance. `Tokens` re-exports these values so existing
/// screens keep compiling while new work can depend on `AppTheme` directly.
enum AppTheme {
    enum Color {
        static let canvas = SwiftUI.Color("Background")
        static let background = canvas
        static let surface = SwiftUI.Color("Surface")
        static let surfaceSecondary = SwiftUI.Color("SurfaceSecondary")
        static let hairline = SwiftUI.Color("Stroke")
        static let stroke = hairline
        static let textPrimary = SwiftUI.Color("TextPrimary")
        static let textSecondary = SwiftUI.Color("TextSecondary")
        static let textTertiary = SwiftUI.Color("TextTertiary")
        /// Light: `#006039`. Dark: high-contrast emerald for icons, links, and highlights.
        static let accent = SwiftUI.Color("Accent")
        static let accentMuted = SwiftUI.Color("AccentMuted")
        /// White input surface in Light mode; elevated card surface in Dark mode.
        static let inputSurface = surface
        static let emerald = SwiftUI.Color("Emerald")
        /// Filled primary buttons stay `#006039` in both appearances.
        static let buttonFill = SwiftUI.Color("ButtonFill")
        static let buttonFillPressed = FlatButton.adaptive(light: FlatButton.pressedFillHex, dark: FlatButton.pressedFillHex)
        static let buttonLabel = SwiftUI.Color("ButtonLabel")
        static let positive = SwiftUI.Color("Positive")
        static let negative = SwiftUI.Color("Negative")

        /// Softly spotlit studio tile behind watch cutouts.
        static let studioTile = FlatButton.adaptive(light: 0xF3F0EA, dark: 0x161D19)
        static let studioTileHighlight = FlatButton.adaptive(light: 0xFFFCF7, dark: 0x24302A)
        /// Quiet Demo tag. Never emerald enamel.
        static let demoPillFill = FlatButton.adaptive(light: 0xE6E8E6, dark: 0x1C211E)
        static let demoPillInk = FlatButton.adaptive(light: 0x3A433E, dark: 0xC5CDC8)
        /// Wishlist Matte Chalk tabs.
        static let matteChalkActiveFill = FlatButton.adaptive(light: 0x111613, dark: 0xF2F4F2)
        static let matteChalkActiveInk = FlatButton.adaptive(light: 0xFFFFFF, dark: 0x0A0F0C)
        static let matteChalkInactiveFill = FlatButton.adaptive(light: 0xECEDEC, dark: 0x161B18)
        static let matteChalkInactiveInk = FlatButton.adaptive(light: 0x5C6761, dark: 0x9AA59F)
        /// Collection view-mode toggle hairline. The only outlined control on Collection.
        static let viewToggleOutline = FlatButton.adaptive(light: 0xD5D8D6, dark: 0x2A332E)
        /// Neutral floating tab bar. No emerald fill or glow.
        static let tabBarFill = FlatButton.adaptive(light: 0xF7F7F6, dark: 0x141716)
        static let tabBarSelectedFill = FlatButton.adaptive(light: 0xE6E7E6, dark: 0x242826)
        /// Collector Pass Tray: crisp light surface, matte `#111212` in Dark mode.
        static let inviteTraySurface = FlatButton.adaptive(light: InviteTray.lightSurfaceHex, dark: InviteTray.darkSurfaceHex)
        static let inviteTrayShareFill = FlatButton.adaptive(light: InviteTray.shareFillLightHex, dark: InviteTray.shareFillDarkHex)
        static let inviteTrayShareInk = FlatButton.adaptive(light: InviteTray.shareInkLightHex, dark: InviteTray.shareInkDarkHex)
        static let inviteTrayJoinedFill = FlatButton.adaptive(light: 0x111212, dark: 0xF4F5F4)
        static let inviteTrayJoinedInk = FlatButton.adaptive(light: 0xFFFFFF, dark: 0x0B0C0C)
        static let tabBarSelectedIcon = FlatButton.adaptive(light: 0x111613, dark: 0xFFFFFF)
        static let tabBarInactiveIcon = FlatButton.adaptive(light: 0x6B736E, dark: 0x8B938E)

        /// Hairline Ghost secondary label. Dark mode uses `#E6EAE7`.
        static let hairlineGhostLabel = HairlineGhost.label
    }

    /// Primary and quiet buttons: one flat color, no gradient, rim, or glow.
    enum FlatButton {
        static let pressedFillHex: UInt32 = 0x004D2E
        static let pressedScale: CGFloat = 0.98
        static let disabledOpacity: CGFloat = 0.45

        static func adaptive(light: UInt32, dark: UInt32) -> SwiftUI.Color {
            SwiftUI.Color(uiColor: UIColor { traits in
                UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
            })
        }
    }

    /// Canonical Option 2 Hairline Ghost tokens for secondary buttons.
    /// Fill stays near-transparent. The only chrome is a 1 pt ink hairline.
    enum HairlineGhost {
        static let fillOpacity: Double = 0.02
        static let strokeOpacity: Double = 0.14
        static let strokeWidth: CGFloat = 1
        static let cornerRadius: CGFloat = 12
        static let pressedOpacity: Double = 0.75
        static let pressedFillOpacity: Double = 0.06
        static let darkLabelHex: UInt32 = 0xE6EAE7
        static let lightLabelHex: UInt32 = 0x102018
        static let compactHeight: CGFloat = 32
        static let compactHorizontalPadding: CGFloat = 12
        static let compactVerticalPadding: CGFloat = 7

        static let label = FlatButton.adaptive(light: lightLabelHex, dark: darkLabelHex)

        static func fill(for colorScheme: ColorScheme, pressed: Bool = false) -> SwiftUI.Color {
            let opacity = pressed ? pressedFillOpacity : fillOpacity
            return colorScheme == .dark
                ? SwiftUI.Color.white.opacity(opacity)
                : SwiftUI.Color.black.opacity(opacity)
        }

        static func stroke(for colorScheme: ColorScheme) -> SwiftUI.Color {
            colorScheme == .dark
                ? SwiftUI.Color.white.opacity(strokeOpacity)
                : SwiftUI.Color.black.opacity(strokeOpacity)
        }

        /// Studio chrome sits on a poster backdrop, so ink follows the poster
        /// rather than the system appearance.
        static func fill(ink: SwiftUI.Color, pressed: Bool = false) -> SwiftUI.Color {
            ink.opacity(pressed ? pressedFillOpacity : fillOpacity)
        }

        static func stroke(ink: SwiftUI.Color) -> SwiftUI.Color {
            ink.opacity(strokeOpacity)
        }
    }

    /// Collection `Add Watch` satin steel. Quiet metallic chrome, not enamel.
    /// The `plus` keeps the brand emerald through `Color.accent`.
    enum BrushedSteel {
        static let topLightHex: UInt32 = 0xFBFBF9
        static let bottomLightHex: UInt32 = 0xECEFE9
        static let topDarkHex: UInt32 = 0x25302A
        static let bottomDarkHex: UInt32 = 0x19221D
        static let pressedTopLightHex: UInt32 = 0xF0F2EE
        static let pressedBottomLightHex: UInt32 = 0xE2E7E1
        static let pressedTopDarkHex: UInt32 = 0x1E2822
        static let pressedBottomDarkHex: UInt32 = 0x141C18

        static let top = FlatButton.adaptive(light: topLightHex, dark: topDarkHex)
        static let bottom = FlatButton.adaptive(light: bottomLightHex, dark: bottomDarkHex)
        static let pressedTop = FlatButton.adaptive(light: pressedTopLightHex, dark: pressedTopDarkHex)
        static let pressedBottom = FlatButton.adaptive(light: pressedBottomLightHex, dark: pressedBottomDarkHex)

        static let cornerRadius: CGFloat = 14
        static let strokeLineWidth: CGFloat = 1
        static let lightStrokeOpacity: Double = 0.14
        static let darkStrokeOpacity: Double = 0.16
        static let lightHighlightOpacity: Double = 0.65
        static let darkHighlightOpacity: Double = 0.08
        static let lightShadowOpacity: Double = 0.06
        static let darkShadowOpacity: Double = 0.28
        static let shadowRadius: CGFloat = 4
        static let shadowPressedRadius: CGFloat = 2
        static let shadowY: CGFloat = 2
        static let shadowPressedY: CGFloat = 1

        static func stroke(for colorScheme: ColorScheme) -> SwiftUI.Color {
            colorScheme == .dark
                ? SwiftUI.Color.white.opacity(darkStrokeOpacity)
                : SwiftUI.Color.black.opacity(lightStrokeOpacity)
        }
    }

    /// Gold, silver, and bronze for the top three, then soft green.
    enum Leaderboard {
        static func badge(rank: Int) -> SwiftUI.Color {
            switch rank {
            case 1: return SwiftUI.Color(uiColor: UIColor(hex: 0xE3B341))
            case 2: return SwiftUI.Color(uiColor: UIColor(hex: 0xBCC6CF))
            case 3: return SwiftUI.Color(uiColor: UIColor(hex: 0xD0925C))
            default: return FlatButton.adaptive(light: 0xDCEBE3, dark: 0x1F3A2D)
            }
        }

        static func badgeInk(rank: Int) -> SwiftUI.Color {
            rank <= 3 ? SwiftUI.Color(uiColor: UIColor(hex: 0x111613)) : Color.textPrimary
        }
    }

    /// Backdrops for today's watch on a profile. Each reference always gets the same one.
    enum TodayGradient {
        private static let palette: [[SwiftUI.Color]] = [
            [FlatButton.adaptive(light: 0xCFE3FA, dark: 0x1D3A5C), FlatButton.adaptive(light: 0xD9CFF7, dark: 0x3A2C63)],
            [FlatButton.adaptive(light: 0xFFE0B8, dark: 0x5C3A17), FlatButton.adaptive(light: 0xF9C3C0, dark: 0x5E2630)],
            [FlatButton.adaptive(light: 0xC8EFD9, dark: 0x174A36), FlatButton.adaptive(light: 0xBFE0F2, dark: 0x17415A)],
            [FlatButton.adaptive(light: 0xF6D0E4, dark: 0x57264A), FlatButton.adaptive(light: 0xCFCBF8, dark: 0x2E2C66)],
            [FlatButton.adaptive(light: 0xFBEDB4, dark: 0x54450F), FlatButton.adaptive(light: 0xC6E8C4, dark: 0x1F4A2A)]
        ]

        /// Swift's `hashValue` changes on every launch, so this sums the characters.
        static func colors(for reference: String) -> [SwiftUI.Color] {
            palette[reference.unicodeScalars.reduce(0) { $0 + Int($1.value) } % palette.count]
        }
    }

    /// Watch Detail stage. Fixed colors: the stage stays green in Light and Dark.
    enum WatchStage {
        static let core = SwiftUI.Color(uiColor: UIColor(hex: 0x1B5A40))
        static let mid = SwiftUI.Color(uiColor: UIColor(hex: 0x0B3324))
        static let edge = SwiftUI.Color(uiColor: UIColor(hex: 0x061C14))
        static let ink = SwiftUI.Color(uiColor: UIColor(hex: 0xF2F7F4))
        static let destructive = SwiftUI.Color(uiColor: UIColor(hex: 0xE08A82))
        static let sheetRadius: CGFloat = 28
        static let sheetOverrun: CGFloat = 600
    }

    /// The scan flow, always on the green stage. Fixed colors, so Light mode looks the same.
    enum ScanPage {
        static let ink = SwiftUI.Color(uiColor: UIColor(hex: 0xF2F7F4))
        static let dim = SwiftUI.Color(uiColor: UIColor(hex: 0xB3C2BA))
        static let accent = SwiftUI.Color(uiColor: UIColor(hex: 0x9FF0C6))
        /// Text on an `ink`-filled pill, like the selected Condition segment.
        static let invertedInk = SwiftUI.Color(uiColor: UIColor(hex: 0x0B1F17))
        /// Checkmark on an `accent`-filled circle.
        static let accentInk = SwiftUI.Color(uiColor: UIColor(hex: 0x0B1F17))
        /// Soft fill for tiles, answer rows, and the condition bar.
        static let panel = SwiftUI.Color(uiColor: UIColor(hex: 0xF2F7F4, alpha: 0.08))
        /// The page edge under the footer, matching the bottom of the stage.
        static let ground = SwiftUI.Color(uiColor: UIColor(hex: 0x061C14))
    }

    /// The round lens a scan looks through. Shares of the page height, so the watch never moves between steps.
    enum ScanLens {
        static let heroShare: CGFloat = 0.43
        static let driftScale: CGFloat = 1.08
        static let floatTilt = 7.0
        static let floatRise: CGFloat = 5
        static let compactShare: CGFloat = 0.27
        static let priceShare: CGFloat = 0.36
        static let ringShare: CGFloat = 0.94
        static let largestRing: CGFloat = 320
        static let lensShare: CGFloat = 0.8
        static let watchShare: CGFloat = 0.98
    }

    /// Tags that float over the green stage. Fixed colors, so they stand out in Light and Dark.
    enum StageTag {
        static let fill = SwiftUI.Color.white
        static let highlight = SwiftUI.Color(uiColor: UIColor(hex: 0x9FF0C6))
        static let ink = SwiftUI.Color(uiColor: UIColor(hex: 0x0B1F17))
    }

    /// Walnut watch box with dark slots and cream stitching.
    enum WatchBox {
        static let light = SwiftUI.Color(uiColor: UIColor(hex: 0x7A4E2D))
        static let mid = SwiftUI.Color(uiColor: UIColor(hex: 0x5A3720))
        static let dark = SwiftUI.Color(uiColor: UIColor(hex: 0x3A2213))
        static let slot = SwiftUI.Color(uiColor: UIColor(hex: 0x25150B))
        static let cushion = SwiftUI.Color(uiColor: UIColor(hex: 0xE4CFAF))
    }

    /// The rescue offer. Gold matches the ribbon on the gift art.
    enum Gift {
        static let gold = SwiftUI.Color(uiColor: UIColor(hex: 0xF1D48F))
        static let paper = SwiftUI.Color(uiColor: UIColor(hex: 0xFBF5E8))
    }

    /// Collector Pass Tray tokens. Neutral matte surfaces, never a muddy green wash.
    enum InviteTray {
        static let darkSurfaceHex: UInt32 = 0x111212
        static let lightSurfaceHex: UInt32 = 0xFFFFFF
        static let shareFillDarkHex: UInt32 = 0xFFFFFF
        static let shareInkDarkHex: UInt32 = 0x0B0C0C
        static let shareFillLightHex: UInt32 = 0x111212
        static let shareInkLightHex: UInt32 = 0xFFFFFF
        static let darkRimOpacity: Double = 0.08
        static let lightRimOpacity: Double = 0.08
        static let backdropDarkOpacity: Double = 0.42
        static let backdropLightOpacity: Double = 0.28
        static let topRadius: CGFloat = 28
        static let slotRadius: CGFloat = 14
        static let apexLift: CGFloat = 13
        static let shareHeight: CGFloat = 48
        static let shareRadius: CGFloat = 14
        static let slotCircle: CGFloat = 38
        static let apexCircle: CGFloat = 44
        static let flankSlotHeight: CGFloat = 108
        static let apexSlotHeight: CGFloat = 120
        static let dash: [CGFloat] = [4, 3]
        static let apexDash: [CGFloat] = [5, 3]

        static func rim(for colorScheme: ColorScheme) -> SwiftUI.Color {
            colorScheme == .dark
                ? SwiftUI.Color.white.opacity(darkRimOpacity)
                : SwiftUI.Color.black.opacity(lightRimOpacity)
        }

        static func slotStroke(for colorScheme: ColorScheme, apex: Bool) -> SwiftUI.Color {
            let opacity = apex ? 0.28 : 0.16
            return colorScheme == .dark
                ? SwiftUI.Color.white.opacity(opacity)
                : SwiftUI.Color.black.opacity(opacity)
        }
    }

    enum Typography {
        static let display = inter(size: 34, weight: .semibold, relativeTo: .largeTitle)
        static let largeTitle = inter(size: 34, weight: .semibold, relativeTo: .largeTitle)
        static let title = inter(size: 22, weight: .semibold, relativeTo: .title2)
        /// One headline per onboarding step. Paywall headlines use `paywallHeadline`.
        static let stepTitle = inter(size: 28, weight: .semibold, relativeTo: .title)
        /// Paywall headlines only. Instrument Serif is slender, so it sits a step above `stepTitle`.
        static let paywallHeadline = instrumentSerif(size: 32, relativeTo: .title)
        /// Rescue offer hero, such as `50% off`.
        static let paywallDisplay = instrumentSerif(size: 80, relativeTo: .largeTitle)
        /// Collection portfolio total only. Other prices stay on JetBrains Mono.
        static let collectionTotal = instrumentSerif(size: 48, relativeTo: .largeTitle)
        /// The line under the lens while a scan runs.
        static let scanStatus = inter(size: 26, weight: .medium, relativeTo: .title2)
        /// The maker and model when a scan finds the watch.
        static let scanName = instrumentSerif(size: 44, relativeTo: .largeTitle)
        /// The same name where it is no longer the headline: the price and Confirm pages.
        static let scanNameSmall = instrumentSerif(size: 30, relativeTo: .title)
        static let title3 = inter(size: 20, weight: .semibold, relativeTo: .title3)
        static let headline = inter(size: 17, weight: .semibold, relativeTo: .headline)
        static let body = inter(size: 17, weight: .regular, relativeTo: .body)
        static let callout = inter(size: 16, weight: .regular, relativeTo: .callout)
        static let caption = inter(size: 12, weight: .regular, relativeTo: .caption)
        static let captionEmphasis = inter(size: 12, weight: .semibold, relativeTo: .caption)
        static let overline = inter(size: 13, weight: .semibold, relativeTo: .caption)
        /// Shared Collection / Wishlist row title: Brand + Model on one line.
        static let watchRowTitle = inter(size: 15, weight: .semibold, relativeTo: .subheadline)
        /// Two-column Wishlist discovery and saved card titles.
        /// Regular Inter keeps the editorial caption quiet under the studio tile.
        static let wishlistCardTitle = inter(size: 14, weight: .regular, relativeTo: .subheadline)
        static let editorialCardTitle = wishlistCardTitle
        static let editorialCardTitleCompact = inter(size: 13, weight: .regular, relativeTo: .caption)
        static let editorialRail = inter(size: 14, weight: .regular, relativeTo: .subheadline)
        static let editorialRailSelected = inter(size: 14, weight: .semibold, relativeTo: .subheadline)
        /// Favorite-brand grid labels. 16 pt so maker names stay crisp on one line.
        static let brandTileName = inter(size: 16, weight: .semibold, relativeTo: .callout)
        /// Shared Collection / Wishlist reference line. Fixed 12 pt mono; never scaled per row.
        static let watchRowReference = mono(size: 12, weight: .medium)
        static let watchRowPrice = mono(size: 15, weight: .medium)
        static let watchRowMetric = mono(size: 12, weight: .medium)
        static let filterPill = inter(size: 13, weight: .semibold, relativeTo: .caption)
        static let mono = mono(size: 16, weight: .medium)
        static let money = mono(size: 28, weight: .bold)
        static let moneyLarge = mono(size: 44, weight: .bold)
        static let moneyPaywall = mono(size: 23, weight: .bold)
        static let moneyCaption = mono(size: 16, weight: .medium)
        /// Compact paywall footer under the trial CTA. Visual size stays 11 pt;
        /// hit targets still expand to 44 pt.
        static let paywallFooter = inter(size: 11, weight: .regular, relativeTo: .caption2)
        /// Social Feed captions stay regular and airy under the post body.
        static let feedCaption = inter(size: 16, weight: .regular, relativeTo: .callout)
        static let feedMeta = inter(size: 13, weight: .regular, relativeTo: .caption)
        /// Hairline Ghost secondary labels stay Inter Medium.
        static let hairlineGhost = inter(size: 16, weight: .medium, relativeTo: .callout)
        static let hairlineGhostCompact = inter(size: 13, weight: .medium, relativeTo: .caption)
        /// Collector Pass Tray friend-slot labels.
        static let inviteTraySlot = inter(size: 13, weight: .medium, relativeTo: .caption)
        static let inviteTrayCodeLabel = inter(size: 12, weight: .regular, relativeTo: .caption)
        static let inviteTrayRedeem = inter(size: 15, weight: .medium, relativeTo: .subheadline)

        static let interRegularName = "Inter-Regular"
        static let interMediumName = "Inter-Medium"
        static let interSemiBoldName = "Inter-SemiBold"
        static let interBoldName = "Inter-Bold"
        static let jetBrainsMonoMediumName = "JetBrainsMono-Medium"
        static let jetBrainsMonoBoldName = "JetBrainsMono-Bold"
        static let instrumentSerifRegularName = "InstrumentSerif-Regular"

        enum Weight {
            case regular
            case medium
            case semibold
            case bold
        }

        static func interName(for weight: Weight) -> String {
            switch weight {
            case .regular: return interRegularName
            case .medium: return interMediumName
            case .semibold: return interSemiBoldName
            case .bold: return interBoldName
            }
        }

        /// Inter for headings, titles, labels, captions, buttons, and Feed text.
        /// Falls back to the system face when a bundled cut is missing.
        static func inter(size: CGFloat, weight: Weight, relativeTo textStyle: Font.TextStyle) -> Font {
            let name = interName(for: weight)
            if UIFont(name: name, size: size) != nil {
                return .custom(name, size: size, relativeTo: textStyle)
            }
            return .system(size: size, weight: fallbackWeight(weight))
        }

        static func isCustomInterAvailable(weight: Weight = .regular) -> Bool {
            UIFont(name: interName(for: weight), size: 16) != nil
        }

        /// JetBrains Mono for prices, deltas, references, and hero balances.
        /// Falls back to the system monospaced face when the bundled cuts are missing.
        static func mono(size: CGFloat, weight: Weight) -> Font {
            let name: String
            switch weight {
            case .regular, .medium:
                name = jetBrainsMonoMediumName
            case .semibold, .bold:
                name = jetBrainsMonoBoldName
            }
            if UIFont(name: name, size: size) != nil {
                return .custom(name, size: size)
            }
            return .system(size: size, weight: fallbackWeight(weight), design: .monospaced)
        }

        static func isCustomMonoAvailable(weight: Weight = .medium) -> Bool {
            let name: String
            switch weight {
            case .regular, .medium:
                name = jetBrainsMonoMediumName
            case .semibold, .bold:
                name = jetBrainsMonoBoldName
            }
            return UIFont(name: name, size: 16) != nil
        }

        /// Instrument Serif Regular for the paywall headline and the Collection total.
        /// Falls back to the system serif when the bundled cut is missing.
        static func instrumentSerif(size: CGFloat, relativeTo textStyle: Font.TextStyle) -> Font {
            if UIFont(name: instrumentSerifRegularName, size: size) != nil {
                return .custom(instrumentSerifRegularName, size: size, relativeTo: textStyle)
            }
            return .system(size: size, weight: .regular, design: .serif)
        }

        static func isCustomInstrumentSerifAvailable() -> Bool {
            UIFont(name: instrumentSerifRegularName, size: 16) != nil
        }

        private static func fallbackWeight(_ weight: Weight) -> Font.Weight {
            switch weight {
            case .regular: return .regular
            case .medium: return .medium
            case .semibold: return .semibold
            case .bold: return .bold
            }
        }
    }

    enum Tracking {
        /// Large hero balances, about -1.1 pt.
        static let hero: CGFloat = -1.1
        /// Collection portfolio total in Instrument Serif. Milder than mono hero tracking.
        static let collectionTotal: CGFloat = -0.8
        /// 28 pt step headlines in onboarding.
        static let stepTitle: CGFloat = -1.1
        /// Paywall headlines in Instrument Serif. Serifs collide under Inter's tight tracking.
        static let paywallHeadline: CGFloat = -0.4
        /// Model name on the found page, in Instrument Serif.
        static let scanName: CGFloat = -0.3
        /// Rescue `50% off` display.
        static let paywallDisplay: CGFloat = -1.6
        /// Screen titles and section headers. Tighter than body headlines.
        static let title: CGFloat = -0.6
        /// Prices, deltas, and watch references.
        static let numeric: CGFloat = -0.4
        /// Inter headlines and titles.
        static let headline: CGFloat = -0.3
        /// Compact labels that still need a slightly tighter fit.
        static let tight: CGFloat = -0.2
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
        /// Canonical horizontal inset for screen content. Matches DESIGN.md `{spacing.md}`.
        static let screenHorizontal: CGFloat = md
    }

    enum Radius {
        static let sm: CGFloat = 10
        /// Hairline Ghost controls that are not capsules use a 12 pt continuous rectangle.
        static let hairlineGhost: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 22
        static let pill: CGFloat = 999
    }

    enum Stroke {
        static let hairline: CGFloat = 1
    }

    enum Motion {
        static let quick = Animation.easeOut(duration: 0.12)
        static let standard = Animation.easeInOut(duration: 0.22)
        static let editorial = Animation.easeInOut(duration: 0.38)
        static let press = Animation.spring(response: 0.28, dampingFraction: 0.72)
        /// Snappy tactile controls: pills, tabs, and button settle.
        static let snappy = Animation.spring(response: 0.28, dampingFraction: 0.86)
        /// Smooth layout and view-morph: sort, search expand, list updates.
        static let morph = Animation.spring(response: 0.38, dampingFraction: 0.90)
        /// Gentle sheet and card reveal.
        static let reveal = Animation.spring(response: 0.46, dampingFraction: 0.92)

        /// One scan status line gives way to the next.
        static let scanWords = Animation.smooth(duration: 0.6)

        /// The scan lens opens into the whole watch. Slower than `reveal`, with no bounce.
        static let lensOpen = Animation.spring(response: 0.7, dampingFraction: 0.95)

        static let scanDrift = Animation.easeInOut(duration: 3.5)
        static let scanFloatSeconds = 2.8
        static let scanFloat = Animation.easeInOut(duration: scanFloatSeconds)

        /// Fast at first, so the last digits settle.
        static let priceRoll = Animation.easeOut(duration: 0.9)

        static func resolved(_ animation: Animation, reduceMotion: Bool) -> Animation? {
            reduceMotion ? .easeOut(duration: 0.12) : animation
        }
    }

    enum TapTarget {
        static let minimum: CGFloat = 44
        static let button: CGFloat = 54
        /// Compact Feed Message control. Hit target still expands to 44 pt.
        static let feedMessage: CGFloat = 32
        /// Full-width Share poster CTA.
        static let sharePosterAction: CGFloat = 49
    }

    enum Layout {
        /// Extra scroll clearance so the last control sits above the floating tab bar.
        static let tabBarClearance: CGFloat = 168
        static let tabBarHeight: CGFloat = 58
        /// Lifts a toast 12 pt above `FloatingIconTabBar`.
        static let toastBottomInset: CGFloat = 80
        static let toastArtwork: CGFloat = 44
        /// Wishlist heart. Centered in a 44 pt target.
        static let wishlistHeartGlyph: CGFloat = 22
        static let buttonHorizontalPadding: CGFloat = 22
        static let portfolioChartHeight: CGFloat = 228
        static let sampleWatchImageSlot: CGFloat = 132
        static let sampleWatchCardHeight: CGFloat = 228
        /// Compact filter / range pill visual height. Hit area stays 44 pt.
        static let filterPillHeight: CGFloat = 28
        static let filterPillHorizontalPadding: CGFloat = 10
        static let headerPillHeight: CGFloat = 36
        static let headerPillHorizontalPadding: CGFloat = 12
        static let tabSelectedWidth: CGFloat = 52
        static let tabSelectedHeight: CGFloat = 44
        static let watchRowArtwork: CGFloat = 84
        static let watchRowVerticalPadding: CGFloat = 10
        static let watchDetailHero: CGFloat = 280
        static let watchDetailChartHeight: CGFloat = 120
        static let watchDetailBrandLogo: CGFloat = 60
        static let moveWatchArtwork: CGFloat = 88
        static let editorialRailUnderline: CGFloat = 2
        static let collectionViewToggleSize: CGFloat = 33
        static let splashLogo: CGFloat = 168
        static let messageAvatar: CGFloat = 44
        static let messageComposerMinHeight: CGFloat = 44
        /// Gap between consecutive message turns.
        static let messageTurnSpacing: CGFloat = 8
        /// Gap between a bubble and its timestamp.
        static let messageTimestampSpacing: CGFloat = 4
        /// Minimum opposite-edge inset so bubbles stay left- or right-aligned.
        static let messageBubbleGutter: CGFloat = 48
        static let unreadBadge: CGFloat = 8
        static let watchContextArtwork: CGFloat = 72
        static let inputShadowRadius: CGFloat = 8
        static let inputShadowY: CGFloat = 2
        /// Two-column Collection cards on a 393 pt phone. Portrait-square studio tile.
        static let collectionTwoColumnArtwork: CGFloat = 168
        static let collectionTwoColumnTileHeight: CGFloat = 190
        static let collectionTwoColumnCardHeight: CGFloat = 236
        /// Three-column Collection cards: square studio tiles with a generously filled cutout.
        static let collectionThreeColumnArtwork: CGFloat = 100
        static let collectionThreeColumnTileHeight: CGFloat = 115
        /// Extra caption room so a two-line Brand + Model title stays inside the equal-height card.
        static let collectionThreeColumnCardHeight: CGFloat = 186
        /// Modest horizontal inset so wide cases stay off the tile edge and heart.
        static let studioTileHorizontalPadding: CGFloat = 8
        /// Tight vertical inset so the watch fills ~94–96% of the tile height.
        static let studioTileVerticalPadding: CGFloat = 3
        /// Width / height for 2-column portrait-square tiles (~1:1.08).
        static let studioTilePortraitAspect: CGFloat = 1 / 1.08
        /// Width / height for 3-column square tiles.
        static let studioTileSquareAspect: CGFloat = 1
        /// Watch cutout fill relative to studio tile height.
        static let studioTileArtworkFill: CGFloat = 0.95
        static let collectionShareCardWidth: CGFloat = 390
        static let collectionSharePreviewMaxHeight: CGFloat = 693
        static let collectionShareHeroArtwork: CGFloat = 220
        static let collectionSharePairArtwork: CGFloat = 196
        static let collectionShareTrioArtwork: CGFloat = 202
        static let collectionShareFlankScale: CGFloat = 0.88
        static let collectionShareGridArtwork: CGFloat = 112
        /// Seven or eight watches, four across.
        static let collectionShareGridMediumArtwork: CGFloat = 104
        /// Nine to twelve watches, three rows.
        static let collectionShareGridSmallArtwork: CGFloat = 84
        static let collectionShareGridRowGap: CGFloat = 12
        static let collectionShareListColumnGap: CGFloat = 20
        static let collectionShareMark: CGFloat = 22
        static let collectionSharePosterInset: CGFloat = 16
        static let collectionSharePosterRadius: CGFloat = 28
        static let collectionSharePosterPadding: CGFloat = 22
        static let collectionShareCTARadius: CGFloat = 14
        static let customPopupMaxWidth: CGFloat = 360
        static let paywallFooterSize: CGFloat = 11
        static let cameraShutter: CGFloat = 72
        /// Inner white disc inside the Halide shutter ring.
        static let cameraShutterInner: CGFloat = 58
        /// Centered translucent viewfinder frame on the full-bleed camera.
        static let cameraReticle: CGFloat = 236
        static let cameraReticleStroke: CGFloat = 1
        static let cameraReticleRadius: CGFloat = 22
        static let cameraHUDGlyph: CGFloat = 17
        static let cameraSearchGlyph: CGFloat = 24
        static let cameraLibraryThumb: CGFloat = 36
        static let cameraHUDScrimHeight: CGFloat = 240
        /// Two-column Wishlist discovery cards with generously scaled watch PNGs.
        static let wishlistDiscoverArtwork: CGFloat = 168
        static let wishlistDiscoverTileHeight: CGFloat = 190
        /// Fixed two-line title slot so every discovery and saved card stays equal height.
        static let wishlistCardTitleHeight: CGFloat = 36
        static let wishlistDiscoverCardHeight: CGFloat = 236
        static let feedPostArtworkHeight: CGFloat = 268
        static let feedPostWatchArtwork: CGFloat = 220
        static let likeBurstGlyph: CGFloat = 84
        static let composePreviewHeight: CGFloat = 220
        static let composeSourceHeight: CGFloat = 76
        /// Fixed end of the locked Feed, so the invite tray always opens at the same point.
        static let feedGateTeaserHeight: CGFloat = 220
        static let commentAvatar: CGFloat = 32
        static let commentReplyAvatar: CGFloat = 24
        /// Replies line up with the text column of the comment above them.
        static let commentReplyIndent: CGFloat = commentAvatar + Space.sm
        static let commentThreadSpacing: CGFloat = 24
        static let commentReplySpacing: CGFloat = 16
        static let collectorProfileAvatar: CGFloat = 72
        static let editProfileAvatar: CGFloat = 88
        static let trayFieldRadius: CGFloat = 14
        static let trayChipHeight: CGFloat = 36
        /// Tray fill below the content, so the keyboard and home indicator never show the page behind.
        static let trayOverrun: CGFloat = 600
        static let notificationThumb: CGFloat = 44
        /// Watch tiles in the Log Wear picker.
        static let logWearTileWidth: CGFloat = 116
        static let logWearCardArtwork: CGFloat = 56
        static let logWearPillHeight: CGFloat = 36
        static let profileBioCharacterLimit: Int = 160
        /// Watch on the green stage of the welcome and value screens.
        static let onboardingStageWatch: CGFloat = 300
        static let onboardingStageWatchMinimum: CGFloat = 170
        static let brandPickerLogo: CGFloat = 56
        static let brandPickerCardHeight: CGFloat = 104
        /// Room the watch keeps on the scan result when the text needs the rest.
        static let scanResultStageMinimum: CGFloat = 260
        static let inviteTrayApexLift: CGFloat = InviteTray.apexLift
        static let inviteTrayShareHeight: CGFloat = InviteTray.shareHeight
    }

    static func applyChrome() {
        let titleFont = UIFont(name: Typography.interSemiBoldName, size: 17) ?? .boldSystemFont(ofSize: 17)
        let largeTitleFont = UIFont(name: Typography.interSemiBoldName, size: 34) ?? .systemFont(ofSize: 34, weight: .semibold)
        let bodyFont = UIFont(name: Typography.interRegularName, size: 17) ?? .systemFont(ofSize: 17)

        let navigation = UINavigationBarAppearance()
        navigation.configureWithDefaultBackground()
        navigation.backgroundColor = UIColor(named: "Background")
        navigation.titleTextAttributes = [
            .font: titleFont,
            .foregroundColor: UIColor(named: "TextPrimary") ?? .label,
            .kern: Tracking.title
        ]
        navigation.largeTitleTextAttributes = [
            .font: largeTitleFont,
            .foregroundColor: UIColor(named: "TextPrimary") ?? .label,
            .kern: Tracking.title
        ]
        UINavigationBar.appearance().standardAppearance = navigation
        UINavigationBar.appearance().scrollEdgeAppearance = navigation
        UINavigationBar.appearance().compactAppearance = navigation
        UINavigationBar.appearance().tintColor = UIColor(named: "Accent")

        UIBarButtonItem.appearance().setTitleTextAttributes([.font: bodyFont], for: .normal)
        UIBarButtonItem.appearance().setTitleTextAttributes([.font: bodyFont], for: .highlighted)

        UITextField.appearance().font = bodyFont
        UITextView.appearance().font = bodyFont

        // The custom floating bar is the only tab chrome. Hide any residual UITabBar.
        UITabBar.appearance().isHidden = true
        UIScrollView.appearance().showsVerticalScrollIndicator = false
        UIScrollView.appearance().showsHorizontalScrollIndicator = false
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}
