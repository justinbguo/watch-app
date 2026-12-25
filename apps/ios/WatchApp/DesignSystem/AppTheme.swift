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
        static let buttonLabel = SwiftUI.Color("ButtonLabel")
        static let positive = SwiftUI.Color("Positive")
        static let negative = SwiftUI.Color("Negative")

        /// Softly spotlit studio tile behind watch cutouts.
        static let studioTile = SoftEnamel.adaptive(light: 0xF3F0EA, dark: 0x161D19)
        static let studioTileHighlight = SoftEnamel.adaptive(light: 0xFFFCF7, dark: 0x24302A)
        /// Quiet Demo tag. Never emerald enamel.
        static let demoPillFill = SoftEnamel.adaptive(light: 0xE6E8E6, dark: 0x1C211E)
        static let demoPillInk = SoftEnamel.adaptive(light: 0x3A433E, dark: 0xC5CDC8)
        /// Wishlist Matte Chalk tabs.
        static let matteChalkActiveFill = SoftEnamel.adaptive(light: 0x111613, dark: 0xF2F4F2)
        static let matteChalkActiveInk = SoftEnamel.adaptive(light: 0xFFFFFF, dark: 0x0A0F0C)
        static let matteChalkInactiveFill = SoftEnamel.adaptive(light: 0xECEDEC, dark: 0x161B18)
        static let matteChalkInactiveInk = SoftEnamel.adaptive(light: 0x5C6761, dark: 0x9AA59F)
        /// Collection view-mode toggle hairline. The only outlined control on Collection.
        static let viewToggleOutline = SoftEnamel.adaptive(light: 0xD5D8D6, dark: 0x2A332E)
        /// Neutral floating tab bar. No emerald fill or glow.
        static let tabBarFill = SoftEnamel.adaptive(light: 0xF7F7F6, dark: 0x141716)
        static let tabBarSelectedFill = SoftEnamel.adaptive(light: 0xE6E7E6, dark: 0x242826)
        /// Collector Pass Tray: crisp light surface, matte `#111212` in Dark mode.
        static let inviteTraySurface = SoftEnamel.adaptive(light: InviteTray.lightSurfaceHex, dark: InviteTray.darkSurfaceHex)
        static let inviteTrayShareFill = SoftEnamel.adaptive(light: InviteTray.shareFillLightHex, dark: InviteTray.shareFillDarkHex)
        static let inviteTrayShareInk = SoftEnamel.adaptive(light: InviteTray.shareInkLightHex, dark: InviteTray.shareInkDarkHex)
        static let inviteTrayJoinedFill = SoftEnamel.adaptive(light: 0x111212, dark: 0xF4F5F4)
        static let inviteTrayJoinedInk = SoftEnamel.adaptive(light: 0xFFFFFF, dark: 0x0B0C0C)
        static let tabBarSelectedIcon = SoftEnamel.adaptive(light: 0x111613, dark: 0xFFFFFF)
        static let tabBarInactiveIcon = SoftEnamel.adaptive(light: 0x6B736E, dark: 0x8B938E)

        /// Soft Enamel Bevel fills. Light emerald sheen is `#0D7A4E` → `#005130`.
        static let enamelEmeraldTop = SoftEnamel.emeraldTop
        static let enamelEmeraldBottom = SoftEnamel.emeraldBottom
        static let enamelEmeraldPressedTop = SoftEnamel.emeraldPressedTop
        static let enamelEmeraldPressedBottom = SoftEnamel.emeraldPressedBottom
        static let enamelPorcelainTop = SoftEnamel.porcelainTop
        static let enamelPorcelainBottom = SoftEnamel.porcelainBottom
        static let enamelPorcelainPressedTop = SoftEnamel.porcelainPressedTop
        static let enamelPorcelainPressedBottom = SoftEnamel.porcelainPressedBottom
        static let enamelGlow = SoftEnamel.emeraldGlow
        static let enamelSpecular = SoftEnamel.specular
        static let enamelDestructive = SoftEnamel.destructive
        /// Hairline Ghost secondary label. Dark mode uses `#E6EAE7`.
        static let hairlineGhostLabel = HairlineGhost.label
    }

    /// Canonical Soft Enamel Bevel tokens. Hex values stay here so tests and
    /// `DESIGN.md` share one source of truth with the runtime `Color`s.
    enum SoftEnamel {
        static let emeraldTopHex: UInt32 = 0x0D7A4E
        static let emeraldBottomHex: UInt32 = 0x005130
        static let emeraldPressedTopHex: UInt32 = 0x0A6842
        static let emeraldPressedBottomHex: UInt32 = 0x003D24
        static let emeraldDarkTopHex: UInt32 = 0x14945E
        static let emeraldDarkBottomHex: UInt32 = 0x006039
        static let emeraldDarkPressedTopHex: UInt32 = 0x0F7A4C
        static let emeraldDarkPressedBottomHex: UInt32 = 0x004D2E

        static let porcelainLightTopHex: UInt32 = 0xFFFFFF
        static let porcelainLightBottomHex: UInt32 = 0xEEF3F0
        static let porcelainLightPressedTopHex: UInt32 = 0xF4F7F5
        static let porcelainLightPressedBottomHex: UInt32 = 0xE3EBE6
        static let porcelainDarkTopHex: UInt32 = 0x24332C
        static let porcelainDarkBottomHex: UInt32 = 0x17241E
        static let porcelainDarkPressedTopHex: UInt32 = 0x1C2923
        static let porcelainDarkPressedBottomHex: UInt32 = 0x121C18

        static let emeraldTop = adaptive(light: emeraldTopHex, dark: emeraldDarkTopHex)
        static let emeraldBottom = adaptive(light: emeraldBottomHex, dark: emeraldDarkBottomHex)
        static let emeraldPressedTop = adaptive(light: emeraldPressedTopHex, dark: emeraldDarkPressedTopHex)
        static let emeraldPressedBottom = adaptive(light: emeraldPressedBottomHex, dark: emeraldDarkPressedBottomHex)
        static let porcelainTop = adaptive(light: porcelainLightTopHex, dark: porcelainDarkTopHex)
        static let porcelainBottom = adaptive(light: porcelainLightBottomHex, dark: porcelainDarkBottomHex)
        static let porcelainPressedTop = adaptive(light: porcelainLightPressedTopHex, dark: porcelainDarkPressedTopHex)
        static let porcelainPressedBottom = adaptive(light: porcelainLightPressedBottomHex, dark: porcelainDarkPressedBottomHex)
        static let emeraldGlow = adaptive(light: 0x006039, dark: 0x3DDC97)
        static let specular = SwiftUI.Color.white
        static let destructive = AppTheme.Color.negative

        static let pressedScale: CGFloat = 0.97
        static let pressedSettle: CGFloat = 1
        static let disabledOpacity: CGFloat = 0.45
        static let specularLineWidth: CGFloat = 1
        static let emeraldGlowRadius: CGFloat = 10
        static let emeraldGlowPressedRadius: CGFloat = 4
        static let emeraldGlowY: CGFloat = 4
        static let emeraldGlowPressedY: CGFloat = 1
        /// Compact filter pills keep a tighter glow that hugs the capsule.
        static let emeraldGlowCompactRadius: CGFloat = 5
        static let emeraldGlowCompactPressedRadius: CGFloat = 2
        static let emeraldGlowCompactY: CGFloat = 2
        static let emeraldGlowCompactPressedY: CGFloat = 1
        static let porcelainShadowRadius: CGFloat = 8
        static let porcelainShadowPressedRadius: CGFloat = 3
        static let porcelainShadowY: CGFloat = 3
        static let porcelainShadowPressedY: CGFloat = 1
        static let porcelainShadowCompactRadius: CGFloat = 4
        static let porcelainShadowCompactPressedRadius: CGFloat = 2
        static let porcelainShadowCompactY: CGFloat = 1
        static let porcelainShadowCompactPressedY: CGFloat = 0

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
        static let compactHorizontalPadding: CGFloat = 10

        static let label = SoftEnamel.adaptive(light: lightLabelHex, dark: darkLabelHex)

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

        static let top = SoftEnamel.adaptive(light: topLightHex, dark: topDarkHex)
        static let bottom = SoftEnamel.adaptive(light: bottomLightHex, dark: bottomDarkHex)
        static let pressedTop = SoftEnamel.adaptive(light: pressedTopLightHex, dark: pressedTopDarkHex)
        static let pressedBottom = SoftEnamel.adaptive(light: pressedBottomLightHex, dark: pressedBottomDarkHex)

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
        static let display = inter(size: 34, weight: .bold, relativeTo: .largeTitle)
        static let largeTitle = inter(size: 34, weight: .bold, relativeTo: .largeTitle)
        static let title = inter(size: 22, weight: .bold, relativeTo: .title2)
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
        /// Attribute pill values. Inter and JetBrains Mono share size and weight.
        static let scanAttributeValue = inter(size: 15, weight: .semibold, relativeTo: .subheadline)
        static let scanAttributeValueMono = mono(size: 15, weight: .semibold)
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
        /// Hairline Ghost secondary buttons use a 12 pt continuous rectangle.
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
        static let confirmWatchArtwork: CGFloat = 108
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
        static let collectionThreeColumnCardHeight: CGFloat = 168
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
        /// Compact pop-up cards hug content and never stretch past this inset
        /// from the overlay edges.
        static let paywallHeroFlank: CGFloat = 124
        static let paywallHeroCenter: CGFloat = 160
        static let paywallHeroOverlap: CGFloat = 40
        static let paywallFooterSize: CGFloat = 11
        static let cameraViewfinder: CGFloat = 348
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
        static let buildingWatchArtwork: CGFloat = 196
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
        static let notificationThumb: CGFloat = 44
        /// Watch tiles in the Log Wear picker.
        static let logWearTileWidth: CGFloat = 116
        static let logWearCardArtwork: CGFloat = 56
        static let logWearPillHeight: CGFloat = 36
        static let profileBioCharacterLimit: Int = 160
        /// Welcome-screen hero watch. Kept below the Dynamic Island with safe-area padding.
        static let onboardingHero: CGFloat = 132
        static let onboardingBenefitIcon: CGFloat = 28
        /// Welcome-screen showcase thumbs. The strip shares leftover width across five watches.
        static let onboardingShowcaseThumb: CGFloat = 72
        static let brandPickerLogo: CGFloat = 56
        static let brandPickerCardHeight: CGFloat = 104
        /// Onboarding Try Identify hero. Tall enough for rectangular watches such as Reverso.
        static let scanTryHero: CGFloat = 228
        /// Result reveal hero. Full watch, scaled to fit, never cropped.
        static let scanResultHero: CGFloat = 196
        /// Identifying header thumbnail.
        static let scanIdentifyThumb: CGFloat = 52
        /// Shared identifying shimmer and result price-history chart slot.
        static let scanChartHeight: CGFloat = 168
        /// Compact attribute pills. Two lines of type, no airy empty card.
        static let scanAttributePillHeight: CGFloat = 64
        static let scanAttributeValueSize: CGFloat = 15
        static let inviteTrayApexLift: CGFloat = InviteTray.apexLift
        static let inviteTrayShareHeight: CGFloat = InviteTray.shareHeight
    }

    static func applyChrome() {
        let titleFont = UIFont(name: Typography.interSemiBoldName, size: 17) ?? .boldSystemFont(ofSize: 17)
        let largeTitleFont = UIFont(name: Typography.interBoldName, size: 34) ?? .boldSystemFont(ofSize: 34)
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
