---
version: alpha
name: TimeBox
description: iOS SwiftUI design system for TimeBox. Tokens document AppTheme; prose is the agent-facing source of truth for look, feel, motion, and pre-merge critique.
colors:
  primary: "#006039"
  on-primary: "#FFFFFF"
  emerald: "#3DDC97"
  light:
    canvas: "#F4F5F3"
    surface: "#FFFFFF"
    surface-secondary: "#E6EEE9"
    hairline: "#D3DDD7"
    text-primary: "#102018"
    text-secondary: "#4B5C53"
    text-tertiary: "#7A8B82"
    accent: "#006039"
    accent-muted: "#D5E8DC"
    positive: "#006039"
    negative: "#9B3A32"
  dark:
    canvas: "#0B100D"
    surface: "#131A16"
    surface-secondary: "#1C2722"
    hairline: "#2C3B34"
    text-primary: "#F2F7F4"
    text-secondary: "#B3C2BA"
    text-tertiary: "#7E8F86"
    accent: "#3DDC97"
    accent-muted: "#163528"
    positive: "#3DDC97"
    negative: "#E08A82"
typography:
  display:
    fontFamily: Inter-SemiBold
    fontSize: 34px
    fontWeight: 600
    letterSpacing: -0.018em
  title:
    fontFamily: Inter-SemiBold
    fontSize: 22px
    fontWeight: 600
    letterSpacing: -0.027em
  paywall-headline:
    fontFamily: InstrumentSerif-Regular
    fontSize: 32px
    fontWeight: 400
    letterSpacing: -0.012em
  collection-total:
    fontFamily: InstrumentSerif-Regular
    fontSize: 48px
    fontWeight: 400
    letterSpacing: -0.017em
  title3:
    fontFamily: Inter-SemiBold
    fontSize: 20px
    fontWeight: 600
    letterSpacing: -0.018em
  headline:
    fontFamily: Inter-SemiBold
    fontSize: 17px
    fontWeight: 600
    letterSpacing: -0.018em
  body:
    fontFamily: Inter-Regular
    fontSize: 17px
    fontWeight: 400
  callout:
    fontFamily: Inter-Regular
    fontSize: 16px
    fontWeight: 400
  caption:
    fontFamily: Inter-Regular
    fontSize: 12px
    fontWeight: 400
  caption-emphasis:
    fontFamily: Inter-SemiBold
    fontSize: 12px
    fontWeight: 600
  overline:
    fontFamily: Inter-SemiBold
    fontSize: 13px
    fontWeight: 600
  money-hero:
    fontFamily: JetBrains Mono
    fontSize: 44px
    fontWeight: 700
    letterSpacing: -0.025em
  money:
    fontFamily: JetBrains Mono
    fontSize: 28px
    fontWeight: 700
    letterSpacing: -0.014em
  money-paywall:
    fontFamily: JetBrains Mono
    fontSize: 23px
    fontWeight: 700
    letterSpacing: -0.017em
  paywall-footer:
    fontFamily: Inter-Regular
    fontSize: 11px
    fontWeight: 400
  mono:
    fontFamily: JetBrains Mono
    fontSize: 16px
    fontWeight: 500
    letterSpacing: -0.025em
rounded:
  sm: 10px
  md: 16px
  lg: 22px
  pill: 999px
spacing:
  xxs: 4px
  xs: 8px
  sm: 12px
  md: 16px
  lg: 24px
  xl: 32px
  xxl: 48px
  xxxl: 64px
motion:
  press:
    duration: 280ms
    timingFunction: ease-out
  quick:
    duration: 120ms
    timingFunction: ease-out
  standard:
    duration: 220ms
    timingFunction: ease-in-out
  editorial:
    duration: 380ms
    timingFunction: ease-in-out
components:
  button-primary:
    backgroundColor: "#0D7A4E"
    textColor: "{colors.on-primary}"
    typography: "{typography.headline}"
    rounded: "{rounded.md}"
    height: 54px
    padding: 22px
  button-primary-pressed:
    backgroundColor: "#0A6842"
    textColor: "{colors.on-primary}"
    rounded: "{rounded.md}"
    height: 54px
  button-secondary:
    backgroundColor: "rgba(0,0,0,0.02)"
    textColor: "{colors.light.text-primary}"
    typography: "{typography.headline}"
    rounded: 12px
    height: 54px
    padding: 22px
  button-secondary-dark:
    backgroundColor: "rgba(255,255,255,0.02)"
    textColor: "#E6EAE7"
    rounded: 12px
    height: 54px
  card:
    backgroundColor: "{colors.light.surface}"
    textColor: "{colors.light.text-primary}"
    rounded: "{rounded.md}"
    padding: 16px
  card-dark:
    backgroundColor: "{colors.dark.surface}"
    textColor: "{colors.dark.text-primary}"
    rounded: "{rounded.md}"
    padding: 16px
  card-selected:
    backgroundColor: "{colors.light.surface}"
    textColor: "{colors.light.accent}"
    rounded: "{rounded.md}"
  card-selected-dark:
    backgroundColor: "{colors.dark.surface}"
    textColor: "{colors.dark.accent}"
    rounded: "{rounded.md}"
  close-button:
    backgroundColor: "{colors.light.canvas}"
    textColor: "{colors.light.text-primary}"
    rounded: "{rounded.sm}"
    size: 44px
  close-button-dark:
    backgroundColor: "{colors.dark.canvas}"
    textColor: "{colors.dark.text-primary}"
    rounded: "{rounded.sm}"
    size: 44px
  canvas:
    backgroundColor: "{colors.light.canvas}"
    textColor: "{colors.light.text-primary}"
  canvas-dark:
    backgroundColor: "{colors.dark.canvas}"
    textColor: "{colors.dark.text-primary}"
  caption:
    backgroundColor: "{colors.light.surface}"
    textColor: "{colors.light.text-secondary}"
    typography: "{typography.caption}"
  caption-dark:
    backgroundColor: "{colors.dark.surface}"
    textColor: "{colors.dark.text-secondary}"
    typography: "{typography.caption}"
  meta:
    backgroundColor: "{colors.light.surface}"
    textColor: "{colors.light.text-tertiary}"
    typography: "{typography.caption}"
  meta-dark:
    backgroundColor: "{colors.dark.surface}"
    textColor: "{colors.dark.text-tertiary}"
    typography: "{typography.caption}"
  hairline:
    backgroundColor: "{colors.light.hairline}"
    textColor: "{colors.light.text-primary}"
    height: 1px
  hairline-dark:
    backgroundColor: "{colors.dark.hairline}"
    textColor: "{colors.dark.text-primary}"
    height: 1px
  chip-muted:
    backgroundColor: "{colors.light.accent-muted}"
    textColor: "{colors.light.accent}"
    rounded: "{rounded.pill}"
  chip-muted-dark:
    backgroundColor: "{colors.dark.accent-muted}"
    textColor: "{colors.dark.accent}"
    rounded: "{rounded.pill}"
  delta-positive:
    backgroundColor: "{colors.light.surface}"
    textColor: "{colors.light.positive}"
    typography: "{typography.mono}"
  delta-positive-dark:
    backgroundColor: "{colors.dark.surface}"
    textColor: "{colors.dark.positive}"
    typography: "{typography.mono}"
  accent-emerald:
    backgroundColor: "{colors.dark.canvas}"
    textColor: "{colors.emerald}"
    typography: "{typography.mono}"
  delta-negative:
    backgroundColor: "{colors.light.surface}"
    textColor: "{colors.light.negative}"
    typography: "{typography.mono}"
  delta-negative-dark:
    backgroundColor: "{colors.dark.surface}"
    textColor: "{colors.dark.negative}"
    typography: "{typography.mono}"
---

# TimeBox design system

Canonical visual, motion, and UI-critique source of truth for the SwiftUI client. Runtime values live in `AppTheme` (`apps/ios/WatchApp/DesignSystem/AppTheme.swift`) and `Assets.xcassets`. If this file and `AppTheme` drift, update both in the same change. Token dimensions use `px` as the DESIGN.md interchange unit; in SwiftUI those values are points.

TimeBox Pass 1–5C rules win whenever a general design reference disagrees. Additive SwiftUI craft in `.cursor/skills/swiftui-design-craft/SKILL.md` is subordinate to this file. Inter stays. Compact same-row tab headers stay on Wishlist and Feed. Collection starts on the portfolio value with no `Collection` title. Profile starts on the collector avatar, name, and handle, with a bare `gearshape` at the top right and no `Your Profile` title. `FloatingIconTabBar` stays. Resting cards stay borderless. Primary CTAs are flat emerald capsules: submit, confirm, trial, and the `Log Wear` pill inside `LogWearCard`. Option 2 Hairline Ghost is the canonical secondary button style: near-transparent fill, a 1 pt ink hairline, Inter Medium labels, and bare icons. Every labeled button shows a bare icon beside the label, with no circular well around the glyph. Text inputs use a white surface and a soft shadow, never a green-tinted fill. Tab roots keep content below the status bar and Dynamic Island. `ScrollView` and `List` containers hide scroll indicators.

## Overview

TimeBox is a collector's instrument: a photo becomes a model, a value, and a portfolio. The UI should feel like a quiet watch box on a workbench — tactile, precise, and unhurried — rather than a marketing site or a generic dashboard.

The north star is Copilot Money's portfolio clarity, with marketplace trust from Depop and Airbnb, and camera-to-result speed from Cal AI and PictureThis. One primary action per screen. Sample prices stay labeled until a licensed source exists.

Key characteristics:

- Adaptive Light and Dark surfaces with a single Rolex-green action color.
- Flat emerald capsule primary buttons, with no gradient, rim, or glow.
- Hairline Ghost secondary buttons: near-transparent fill, a crisp 1 pt ink stroke, 12 pt rounded rectangles or compact capsules, and a quiet opacity press. Compact labels own their horizontal and vertical padding so the capsule outline stays unclipped.
- Borderless tactile cards: contrast plus a soft bottom lip, never a resting stroke.
- Transparent collectible watch PNGs and Style A enamel / brushed-metal icons.
- Inter for language, JetBrains Mono for money and references. Instrument Serif Regular is reserved for the paywall headline, the Collection total, and watch names in the scan flow.
- Press, spring, and haptic feedback that confirm touch without decorating the session.
- Home-screen icon: white isometric `TB` cube on `#006039`, Soft Tuck top and `B` faces, three straight-line cuts on the `B` right edge.
- Cold start: full-bleed `#006039` launch screen, then the Soft Tuck cube spins, bursts open into 14 watches, pulls them back in, and rests as the plain logo before the app fades in. No white flash. Launch and overlay share one 168 pt `LaunchLogo`, both centered on the full screen.

## App icon

The TimeBox home-screen mark is a full-bleed `#006039` square with a solid white 30° isometric cube. The left face reads `T`, the right face reads `B`, and the top face carries a cupped watch whose strap runs parallel to the cube edges at +45°. Soft Tuck shortens the top plane to 91% depth, tucks the `B` face to 95% depth, and recenters the watch. The shortened top plane sits dead-flush with the `B` face's top-right bevel. Three subtle straight-line cuts mark the right edge of the `B`: a top-right chamfer, a middle waist V-notch, and a bottom-right chamfer. Keep the mark readable at 60 px.

Ship the opaque `1024×1024` RGB PNG with no alpha in `apps/ios/WatchApp/Resources/Assets.xcassets/AppIcon.appiconset/timebox-appicon-1024.png`. `Contents.json` uses the universal iOS 1024 slot. The vector master lives at `docs/brand/timebox-appicon.svg`. Onboarding, paywall, and Profile keep their current heroes. The launch screen and `SplashOverlay` are the only in-app placements of the Soft Tuck cube: `LaunchLogo` on `LaunchBackground` (`#006039`). `LaunchLogo` ships as 168 / 336 / 504 px `@1x` `@2x` `@3x` so `UILaunchScreen` draws the same 168 pt cube as `SplashOverlay`. `SplashOverlay` ignores safe area on the logo-centering container so the cube sits on the same full-screen center as `UILaunchScreen`. Dark and tinted App Icon appearances wait for dedicated artwork.

## Colors

`#006039` remains the brand action green for links, selected card borders, and positive deltas. Light-mode accents use that green. Dark mode switches interactive accents, links, highlights, and positive deltas to emerald `#3DDC97` so they stay readable on `#0B100D`. Primary buttons use a flat `#006039` fill (`#004D2E` pressed) with white labels in both appearances.

Surfaces separate by contrast, not by outline:

- Light: `{colors.light.surface}` cards on `{colors.light.canvas}`.
- Dark: `{colors.dark.surface}` cards on `{colors.dark.canvas}`.

Secondary surfaces (`surface-secondary`) hold close chips, fields, and quiet fills. Hairlines (`hairline`) divide grouped rows. They are not card borders. Negative deltas use the appearance-specific negative token. Tertiary text is quiet metadata, not body copy; keep essential labels on primary or secondary. Do not invent extra brand colors, gradient text, or decorative glass.

## Typography

Headlines and body copy use bundled Inter through `AppTheme.Typography.inter(size:weight:relativeTo:)`. Regular tokens use `Inter-Regular`, medium tokens use `Inter-Medium`, and header tokens use `Inter-SemiBold`. `Inter-Bold` stays bundled for the Google mark. Prices, deltas, references, Watch Detail balances, and other numeric metrics use bundled JetBrains Mono through `AppTheme.Typography.mono(size:weight:)`. Instrument Serif Regular, through `AppTheme.Typography.instrumentSerif(size:relativeTo:)`, is used only for the paywall headline (`paywallHeadline`, 32 pt), the rescue `50% off` display (`paywallDisplay`, 80 pt), the Collection portfolio total (`collectionTotal`, 48 pt), and scan watch names (`scanName`, 44 pt; `scanNameSmall`, 30 pt, on the price and Confirm pages). The locked Collection total keeps the blur and the small lock glyph. Inter and Instrument Serif tokens use `relativeTo:` so they follow Dynamic Type; keep that mapping when adding sizes. Watch listing card titles stay unbolded `Inter-Regular` at 13–14 pt, single-line with tail truncation. Social Feed captions stay regular Inter with generous line spacing and softened secondary weights. Settings lists the SIL Open Font License notices for Inter, JetBrains Mono, and Instrument Serif.

Tracking is size-specific and lives on `AppTheme.Tracking`:

- Mono hero balances: `-1.1` pt (`hero`).
- Collection total in Instrument Serif: `-0.8` pt (`collectionTotal`).
- Screen titles and section headers: `-0.6` pt (`title`). Keep header tracking in the `-0.5` to `-0.8` pt range.
- Scan watch names in Instrument Serif: `-0.3` pt (`scanName`).
- Paywall headlines in Instrument Serif: `-0.4` pt (`paywallHeadline`).
- Prices, deltas, and references: `-0.4` pt (`numeric`).
- Inter headlines: `-0.3` pt (`headline`).
- Compact labels: `-0.2` pt (`tight`).

Do not apply display tracking to body copy. Changing mono numbers use tabular digits so they do not jitter. The Collection total uses Instrument Serif proportional figures. Watch Detail and Wishlist Detail titles stay one line with `lineLimit(1)` and `minimumScaleFactor(0.8)`.

## Layout

Spacing follows `AppTheme.Space` on a 4 pt base. Screen padding is typically `{spacing.md}` and the canonical token is `AppTheme.Space.screenHorizontal`. Welcome, question, and brand-picker screens keep their header titles fully visible: titles sit outside the options `ScrollView`, use `.fixedSize(horizontal: false, vertical: true)` and `.layoutPriority(1)`, and never compress when a long list shares the screen with a pinned Continue dock. The welcome showcase hero stays below the status bar / Dynamic Island, the five-watch strip shares leftover width so it cannot push the parent `VStack` past the viewport, and the three value props sit as compact single-line rows so `Get Started` and `Explore Demo Collection` stay above the fold. Tab and pop-up headers sit tight to the safe area. Feed keeps primary actions on the same row as the title (`TabScreenHeader`). Wishlist keeps a tight `Wishlist` header with one bare search icon. Feed also keeps a bell and a messages icon on that row, including while the invite gate is showing. A locked Feed still shows the real collector posts: the first three scroll freely, a blurred teaser of the next post sits below them, and a bottom-anchored Collector Pass Tray slides up after the collector scrolls past the third post. A hidden Feed tab never presents that tray and never hides `FloatingIconTabBar`. The tray keeps Feed posts visible above a soft dim, uses a close `×`, and opens 48 pt before the end of a fixed-height teaser. After a dismissal it opens again once the collector scrolls back 120 pt and returns, or pulls 32 pt past the end. Unlocked Feed scrolls the full list with no gate. Collection drops the title header and starts with the portfolio value below the top safe area, with comfortable breathing room under the status bar and Dynamic Island. Profile drops `Your Profile` and starts with the avatar, name, handle, and Upgrade pill. `LogWearCard` sits directly below the Editorial Rail timeframe row when the collection has at least one watch. Timeframes (`1M` `3M` `6M` `1Y` `ALL`) and sort (`Value`, `Gain/Loss`, `Recent`, `Brand`) are Editorial Rail tabs: bare text with a 2 pt active underline in primary ink, muted inactive labels, and no emerald pills. The Collection watch-list header row is an `HStack`: Editorial Rail sort tabs lead the watch-list header row; a bare `plus` that opens Add Watch, the cycling view-mode icon, and a bare `Share` icon sit at the trailing edge. Watch Detail keeps a bare `<` chevron back button with a 44 pt hit target and no circular well, and drops the generic `Watch` title. Bare `pencil` and muted red `trash` icons sit at the trailing edge of that row; `trash` always asks for confirmation. Feed keeps the `Feed` header with no subtitle line, so the first post sits cleanly below the title. Saved Wishlist cards open a compact manage pop-up instead of a pushed detail screen. Confirm Watch drops `Your first watch`. Do not add chrome titles that only repeat the screen the collector is already on.

Hide visible scroll bars across the entire app. Every `ScrollView` and `List` uses `.scrollIndicators(.hidden)`. Do not leave a bright indicator cutting through charts, cards, or lists.

Do not nest containers. Grouped rows share one rounded tactile surface with hairline dividers. Grids keep uniform equal-height cells: sample-watch tiles, option rows, and plan cards in the same group share height. Favorite-brand tiles use a 56 pt mark, 16 pt semibold name on one line, and a 104 pt card so the first rows sit cleanly above Continue. The onboarding goal rows use one SF Symbol each in the accent color. Scrollable tabs keep `AppTheme.Layout.tabBarClearance` (168 pt) above `FloatingIconTabBar`.

Touch targets are at least 44 pt. Primary and secondary buttons use a 54 pt minimum height. If a glyph is smaller than 44 pt, expand the hit area; do not grow the mark just to fill the target.

Collection and Wishlist share `WatchListRow` on Collection list mode: an `84×84` watch cutout, single-line Brand + Model at 15 pt semibold, a fixed JetBrains Mono 12 pt reference, and right-aligned values that never truncate. Vertical padding is 10 pt with hairline separators. Collection two-column and Wishlist discovery / saved cards use Editorial Floating Caption: a softly spotlit portrait-square studio tile (~1:1.08, ~190 pt tall on a 393 pt phone, 16 pt corners, zero border; dark `#161D19` with a radial highlight, warm matte in Light mode), 3 pt vertical and 8 pt horizontal inner padding, and a transparent watch PNG that fills about 94–96% of the tile height so dials, bezels, and bracelets read at a glance. The bare heart sits top-right. Below the tile: a single-line unbolded Regular Inter title with tail truncation and a 14 pt JetBrains Mono price tucked 4 pt below the title text. Three-column Collection cards keep a square studio tile and floating caption at a compact scale, with the same 3 pt vertical padding and a cutout that fills nearly the full tile height. The caption is a Brand + Model title that may wrap to two lines, with tail truncation after that, inside the equal-height card. Catalog reference rows use the same 84 pt artwork. Confirm Watch uses a 72 pt thumbnail. Watch Detail sets a 280 pt watch on a deep green stage (`AppTheme.WatchStage`, the same in Light and Dark) under a pinned header. A 28 pt-cornered sheet starts 24 pt below the watch. The watch and sheet scroll together, and the sheet never covers the watch. The sheet holds the name, reference, a 60 pt maker logo, price, gain, a full-width 120 pt `PortfolioChartView`, an Editorial Rail for timeframes, and plain detail rows with no nested card. Makers without a bundled logo show none. A readout slot above the chart shows price and date while a finger is down, and keeps its space when hidden. With no valuation, the watch takes the full width. Wishlist is an always-alive discovery screen: a tight `Wishlist` header with one bare search icon, horizontal Matte Chalk `Saved` / `For you` / `All` / brand tabs, and a 2-column equal-height grid. Discovery and saved captions use a single-line left-aligned `Brand Model` title with tail truncation. Brand-filtered tabs omit the maker and show the model only. Missing studio photos use a restrained titanium `watch.analog` silhouette, never a neon-green placeholder. Hearts are 22 pt in `textPrimary` (dark in Light mode, white in Dark mode): outline when unsaved, filled when saved. They have no circular well, and cards have no border. `For you` shows 10 unique recommended watches, prioritized around the onboarding favorite brand. Tapping a Wishlist card opens `WishlistDetailView`, built on the same `WatchDetailPage` as Collection Watch Detail, with target price, notes, a pinned save button, and Move to Collection. Only the heart saves or removes. The save toast sits 12 pt above the tab bar with `Set target`; the removal toast offers `Undo`. Add Watch opens camera-first as Option 3 Minimalist Halide HUD: a true full-bleed live preview behind the status bar and home indicator, a bare top-left `×` and top-right flash toggle, a thin translucent rounded reticle with the Inter Regular caption `Align watch dial`, a pure white shutter with no green ring, photo library on the left, and one bare 24 pt Search glyph on the right. There is no mode rail. The Search header pairs a back chevron with a top-right `plus` that opens the manual form. Search and later Add Watch stages keep the full-card overlay. The All tab groups cards by brand and shows only watches with a picture; brand tabs and search list every model on the server. A missing price reads `No estimate yet` and is never blurred. A watch with one known price and no history shows the price alone, with no chart, timeframes or gain. Scrollable Collection, Wishlist, and Profile content keep `AppTheme.Layout.tabBarClearance` above `FloatingIconTabBar`. Do not pin a collapsing portfolio header on Collection scroll.

## Elevation & Depth

Resting cards, rows, and containers have no stroked borders. Depth comes from surface contrast plus the shared `tactileCard` / `tactileOption` bottom lip and shadow. A crisp `#006039` / `#3DDC97` border appears only on the selected state of an onboarding option or brand tile. A selected paywall plan has the same border over an emerald wash. Saved Wishlist cards never draw a green border.

Primary buttons are flat `#006039` capsules. On the dark onboarding pages they are white capsules with black text (`FlatButtonKind.white`). They have no gradient, rim, shadow, or glow. A press darkens the fill to `#004D2E` and scales to `0.98`. Hairline Ghost secondary buttons stay flat: `Color.black.opacity(0.02)` fill in Light mode, `Color.white.opacity(0.02)` in Dark mode, and a 1 pt hairline (`Color.black.opacity(0.14)` Light, `Color.white.opacity(0.14)` Dark). They have no gradient, bevel, or shadow. Pressed Hairline Ghost drops to `0.75` opacity and a `0.06` press tint, with no bounce. Do not add a decorative halo or a hard offset shadow. Hairline dividers inside a grouped surface remain structural strokes. The Hairline Ghost stroke is reserved for secondary buttons, not cards.

Watch artwork and Style A icons sit on a clear background. List rows, detail heroes, and catalog drills keep transparent cutouts with no boxed tile, inner border, filled plate, mask, or photo outline. Collection and Wishlist grid cards place that same transparent PNG inside a borderless studio tile. Two-column tiles stay portrait-square (~1:1.08). Bundled `watch-<slug>` cutouts are trimmed to the opaque watch with a 10 px safety margin so the watch occupies about 97% of its own image height. Scale the cutout with `.scaledToFit()` filling the studio stage, with 3 pt vertical and 8 pt horizontal tile padding, so the watch fills about 94–96% of the tile height and lugs, crowns, and bracelet links stay visible. `WatchArtworkView` is the one place that picks a picture, in this order: the bundled cutout when it shows that exact look, TimeBox's generated picture, the collector's own photo, then the titanium `watch.analog` silhouette. Never match a cutout by style or model family, because a different watch would pass for theirs. An own photo keeps its rectangle with rounded corners. Scan result heroes keep the full watch in frame, including tall rectangular cases.

## Shapes

Corners use continuous squircles from `AppTheme.Radius`: 10 pt small, 16 pt cards and buttons, 22 pt large, pill for chips and the floating tab bar. Close is a bare `xmark` in a 44 pt hit target.

When two rounded shapes sit close with an even inset, keep them concentric: outer radius ≈ inner radius + padding. If the inset is large or uneven, choose each radius on its own. Prefer `RoundedRectangle(..., style: .continuous)`.

Optical alignment beats mathematical centering. Center the hit area first. If an SF Symbol still looks heavy or off-axis next to its label, nudge the glyph 1–2 pt and leave the target still. A triangular or directional mark may sit toward its point. Icon weight should match adjacent Inter: regular labels take a lighter symbol, headlines take semibold.

Button content follows three configurations from `FlatButtonLabel`:

- Icon + text: a crisp bare SF Symbol beside the label, with no circular well around the icon. Center the icon-and-label pair as one unit. Do not pin the icon to the leading edge of a full-width button. This applies to every labeled button, including Add, Edit, Delete, Upgrade, Share, Hide values, Search, and Message.
- Text-only: no phantom icon slot. The label sits dead center.
- Icon-only: optically center the SF Symbol in the circle or capsule. `ButtonGlyph.opticalOffset(for:)` nudges asymmetric marks such as `chevron.left`, `arrow.up`, `magnifyingglass`, `camera`, `pencil`, and `trash`.

Compact pills keep a 28 pt or 36 pt visual height and expand the hit target to 44 pt.

## Motion & Micro-interaction

Motion exists to confirm touch, show state, keep spatial continuity, or prevent a jarring cut. If the purpose is only decoration, and the collector will see it often, skip it.

Frequency gate:

- Tab switches, scrolling, and other high-frequency actions stay immediate. Tabs are peers: do not slide between them. `RootTabView` already swaps a mounted `ZStack`.
- Press feedback is near-imperceptible: `FlatButtonStyle` scales to `0.98` and darkens the fill with `AppTheme.Motion.press`. Hairline Ghost secondary buttons use opacity and a light press tint with `AppTheme.Motion.quick`, and they do not bounce. Cards and option tiles keep `TactileButtonStyle`.
- Sheets, paywalls, and onboarding steps may use standard or editorial timing.
- Cold start takes the delight budget: `SplashOverlay` spins the cube two turns, splits it along its three faces at 1 s, and throws out 14 watches on a spring that overshoots and settles by 1.65 s. At 1.75 s they stretch outward, then snap back by 2.3 s. The cube wobbles on impact and rests as the plain logo from 2.75 s to 4.25 s. Watches elongate up to 30% along their path at speed, a splash-only effect. `mediumImpact()` fires on the burst and on the close. Watches scatter at mixed sizes, tilts, and strap shapes, never in rows, and none overlap at full spread. Splash watches use `splash-<slug>` angled views and never flip fully, because a full flip exposes a flat cutout. They start at 0.2 scale behind the cube, a splash-only exception to the scale-in rule. Reduce Motion keeps the still cube and a fade. Timing lives in `SplashBurst`.
- First-run and success moments may take the delight budget. The welcome watch changes every 3 s, each with its price, a mini gain chart that draws itself in, and one collector. Tags keep their spots, and no emoji floats over the watch. It stays still under Reduce Motion. The onboarding scan is one pass: the line restores color to a dimmed watch, facts appear in a row under the frame, never over it, and the corners turn emerald on the match. Personalizing lights a 60-tick bezel for about 5 s while the collector’s own answers land as chips. Do not add another timed loader. The rescue gift may use a drop, a shake, and one 4 s confetti burst; Reduce Motion replaces all three with fades. The lid drops back on after the reveal, so the offer never shows a half-open box.

SwiftUI springs and timing:

- Prefer `Animation.spring(response:dampingFraction:)` for anything a finger can interrupt: press, sheet settle, snap-back, chart scrub follow-through. DESIGN.md motion tokens record duration and a CSS-style curve for interchange; SwiftUI implements press as `AppTheme.Motion.press`.
- Shared springs live on `AppTheme.Motion`: `snappy` (response `0.28`, damping `0.86`) for tactile controls, tab capsules, and filter pills; `morph` (response `0.38`, damping `0.90`) for search expand, sort reorders, and list updates; `reveal` (response `0.46`, damping `0.92`) for sheet and card reveals. Tab content still swaps in place with no slide.
- Default UI settle: damping near `1.0` (no bounce), response `0.28`–`0.40`. The shipped press spring is response `0.28`, damping `0.72`.
- Add bounce only when the gesture itself carried momentum, such as a flick or drag release.
- Timing curves: enter and exit with ease-out; on-screen morphs use ease-in-out. Never use ease-in on UI. `AppTheme.Motion.quick` is 120 ms ease-out; `standard` is 220 ms ease-in-out; `editorial` is 380 ms ease-in-out for rare narrative moments.
- Keep ordinary UI motion under 300 ms. Sheets and the platform navigation transition may run longer. Exit is a bit faster than enter.
- Animate `scale`, `opacity`, and offset. Do not animate layout width, height, or padding for decoration.
- Never appear from `scale(0)`. Start near `0.95`–`0.97` with opacity if a surface must scale in.
- Interruptible motion retargets from the current on-screen value. A second tap must reverse or redirect without waiting for the first animation to finish. Do not lock input during a transition.
- Feedback lands on press-in. The action commits on press-out. Disabled and loading buttons do not press-scale into a false affordance; they drop to 0.45 opacity.
- Honor Reduce Motion: keep opacity and color that explain state; drop large slides, parallax, and overshoot. Crossfade instead.

Haptics pair with the visual on the same frame, one event per semantic commit, through `Haptics`:

- `selection()` — tab change, option pick, range pill, chart scrub tick.
- `lightImpact()` — secondary buttons, close, icon actions, likes.
- `mediumImpact()` — primary buttons and other commits.
- `success()` — the first value in onboarding or a finished save.

Haptics never fire as the only feedback, never fire per scroll frame, and no-op in tests. Respect the collector's Profile toggle.

## Voice & Content Strategy

Copy is clean, collector-specific, and properly punctuated. Questions end with `?`. Headers, section labels, buttons, and empty states use sentence case or title case. Never render all-caps headers. Do not add small eyebrow headers above titles; the headline carries the screen.

Use the product's own nouns: TimeBox, Collection, Wishlist, Feed, Messages, Profile, Move to Collection. The App Store listing name is TimeBox: Collection Tracker. The home-screen display name is TimeBox. Buttons name the outcome (`Log Wear`, `Post`, `Claim 50% off`). Empty states say what belongs there and offer the add action. Errors keep entered data and suggest the next step. Prices use `PricingCatalog` copy: `$4.16/mo` billed `$49.99/year`, Monthly `$9.99/mo`, Lifetime `$149.99`, rescue `$2.08/mo` billed `$24.99/year`. Demo collections show a quiet charcoal `Demo` pill beside the portfolio value, never emerald. Demo watches are sample data and do not count toward the Free 10-watch cap. The first owned watch replaces the demo collection. Only the onboarding brand figures say they are samples; no other screen labels values as sample data. Watch Detail has no caption under the chart, and Details never repeats gain/loss or return. Box, Papers, and Reference match live in Details rows. `Wears` sits directly under `Condition`.

Remove stiff placeholder disclaimers from onboarding and paywall surfaces. Keep product copy, comments, tests, and docs free of unrelated personal names. Collection, Confirm Watch, and Wishlist prices may come from the market cache when it is available; the chrome and type stay the same.

## Components

Implement from `apps/ios/WatchApp/DesignSystem/` and `@apps/ios/WatchApp/DesignSystem/Components.swift`. Do not restyle a screen with one-off chrome when a shared component already exists.

- **Buttons:** Flat emerald is the primary CTA style (`FlatButtonStyle`, `FlatButtonFill`, `FlatButtonLabel`, `PrimaryButton`, `CompactHeaderPillButton`). Option 2 Hairline Ghost is the secondary source of truth (`HairlineGhostButtonStyle`, `HairlineGhostFill`, `HairlineGhostLabel`, `SecondaryButton`, `IconActionButton`, `TertiaryDestructiveButton`) in `Components.swift`, with tokens on `AppTheme.HairlineGhost`. The flat emerald fill marks primary CTAs, compact header pills, and the send circle. Collection `Log Wear` uses `LogWearCard`: a white card with a flat `buttonFill` pill. The floating tab bar stays neutral, with a muted selected capsule and no emerald fill or glow. Secondary buttons use Hairline Ghost: Collection `Share`, Feed `Message`, Wishlist `Move to Collection`, Profile tester actions, and other utility buttons. Standard secondary buttons are capsules, like the primary button. Feed `Message` uses a compact capsule about 32 pt tall. Labels are Inter Medium (`#E6EAE7` in Dark mode, primary ink in Light mode). Destructive tertiary actions stay borderless muted red text with a bare trash icon below the secondary row. Icon-first: a crisp bare SF Symbol, alone or beside a short label. Close is `xmark`. Add is a bare `plus` or a `plus` + `Add` pill. Never put a circular well around a button icon. Primary minimum height 54 pt, press-scale, disabled and loading states with a centered `ProgressView`.
- **Inputs:** `LabeledField`, search fields, notes editors, and the message composer use `watchInputField()` / `watchSearchField()`. Light mode is a white surface with a soft shadow. Dark mode is an elevated card surface with a soft shadow. No green-tinted fill and no harsh resting border.
- **Locked prices:** after the one-time Free reveal, Collection keeps photos and names readable and blurs the total, gain, and row prices. The chart line and area stay visible, with no control on the chart. One small `lock.fill` in secondary ink sits beside the blurred total. Rows show a blurred price and a tiny lock aligned right, with no pill and no border. A row tap opens the watch. Tapping a blurred value or lock opens the paywall. Watch Detail uses the same quiet lock: blurred market price, visible sparkline, and cost basis still visible below. Profile and Leaderboard blur totals the same way. VoiceOver reads `Locked, unlock with Pro` and never the dollar amount. Scrolling tab roots paint an opaque status-bar mask so content never sits behind the clock. Share Collection hides values and locks that control. Leaderboard keeps ranks and handles visible.
- **Confirm Watch:** sits on the green stage (`WatchDetailStage`) in Light and Dark mode. A 112 pt watch, name, and reference sit at the top, then `What did you pay?` with a 52 pt mono amount (`PriceEntry`) directly on the page, `Condition` as one 4-segment pill (`Fair`, `Good`, `Excellent`, `Unworn`), `What came with it?` as two side-by-side `Box` and `Papers` tiles with check circles, and one `Add its story` row that opens `WatchStoryTray` (`EditTray` with condition notes, extras, origin, horizontal marketplaces row, personal tags, and `Notes`). Saving advances to `WatchSavedView`, which shows the updated collection total, the watch floating on the stage background, `See my collection`, and `Scan another`. Tags live in the note text. Only one marketplace can be picked. Custom tags stay for the next watch, and a long press deletes one. The page never repeats the estimate, its sources, the price report, or the collection total. A gain worked out from similar watches says `Worth about`. Swiping the page puts the keyboard away. The cost basis tray uses the same `PriceEntry`. Brand and model are read-only after a match. A watch the server does not list skips the result page, so its estimate, sources, and report come first here, above editable name fields. `Enter manually` keeps Brand, Model, Reference, and Estimated value editable.
- **Cards and options:** `Card`, `tactileCard`, `tactileOption`. Resting state has no stroke. Selected onboarding options and brand tiles may draw the accent border. Paywall plans use `PaywallPlanPicker`.
- **Grouped rows:** `GroupedSection` + `GroupedRow` with hairline dividers. Interactive rows show an SF Symbol, a Style A icon, or a real brand mark.
- **Artwork:** `WatchArtworkView` for watches, `StyleAIcon` for the twelve enamel / metal `icon-*` assets with original rendering, `BrandLogoView` for square Light/Dark watchmaker marks.
- **Chrome:** `TabScreenHeader`, `FloatingIconTabBar`, `PortfolioChartView`, `SplashOverlay`.
- **Pass 4 primitives:** `WatchListRow`, `DemoPill`, `LogWearCard`, `CheckboxMark`. Live in `apps/ios/WatchApp/DesignSystem/Primitives.swift`. Collection timeframes and sort use `EditorialRailTab`. Wishlist discovery tabs use `MatteChalkTab`. Grid cards use `StudioWatchTile` (portrait-square on 2-column, square on 3-column) and `EditorialFloatingCaption`.
- **Pass 5B primitives:** `CustomPopupOverlay` in `DesignSystem/CustomPopupOverlay.swift` is the reusable in-app pop-up: spring scale + fade backdrop, tap-outside dismiss, and a close `×`. `CollectionViewModeSwitcher` is one bare icon button that cycles list, two-column, and three-column layouts and swaps its icon with the current mode. The glyph has no circular well. `CollectionWatchCard` lives with Collection. `CollectionShareCardView` is the TimeBox story poster; `CollectionShareRenderer` writes a `@3x` PNG through `ImageRenderer`.
- **Pass 5C pop-ups:** every former sheet and full-screen cover uses `CustomPopupOverlay`. Compact cards hug their content and never stretch into a full-screen void. They stay one scroll view at every height, because swapping layouts when the keyboard opens drops text focus. The overlay is a `ZStack` of a dimmed backdrop and the card, with no outer `GeometryReader`. The overlay identifier lives on a non-interactive marker so child controls keep their own identifiers. Tab-root pop-ups attach outside the hidden navigation bar, and full-card sheets draw their own title row. A pop-up over a pushed page must not contain a `NavigationStack`, because a nested stack pops the outer one. Full cards host Add Watch search / catalog / confirm, Move to Collection, Compose, Edit, and other multi-step flows. Full cards add drag-down dismiss and inset below the status bar. Paywall ignores backdrop and drag dismiss. Short prompts such as reminders, redeem, report, and legal stay compact cards. Share Collection uses the full-screen overlay style on a pure black canvas with a floating content-height poster card. The paywall uses it too. The Add Watch camera HUD also uses the full-screen overlay style with no outer card frame, drag handle, or title block. The Feed invite gate uses the bottom tray style: edge-to-edge, 28 pt top corners, no grabber, a close `×` in the tray header, and a tray surface that fills the bottom safe area through the home indicator.
- **Share your collection:** a content-hugging Story Poster floating on a pure matte black (`#000000`) canvas. The card uses a 16 pt horizontal inset, 28 pt continuous corners, 22 pt inner padding, and a 1 pt inner specular rim. Each backdrop lights the poster with a radial studio spotlight behind the watches and a vertical studio gradient into a deeper lower half. Black is the default; Deep Forest, Warm Charcoal, Midnight Navy, and Champagne Ivory keep the same lighting structure. Top-left is the TimeBox cube mark plus `TimeBox` wordmark; top-right shows a muted JetBrains Mono month/year stamp. The close `X` and editor chrome stay off the exported image. Featured watches cap at `SharePosterConfig.maxWatches = 12`: one watch is a ~220 pt solo hero, two or three form a tightly overlapped cluster with a ~202 pt center watch, and four to six use a two-row studio showcase of 112 pt watches with a 12 pt row gap and centered short rows. Seven or eight use 104 pt watches four across, and nine to twelve use 84 pt watches in three balanced rows. From seven watches up, the list becomes two columns read left to right: model on the first line, muted brand and mono price on the second, no reference. Hairline rules frame Inter Medium spec rows with muted references and right-aligned mono values, separated from the hero by a fixed `20 pt` gap so the card height adapts to the featured watch count without dead vertical space. The footer shows watch count, optional `+M more`, and the total value. Collectors can hide values, pick a studio backdrop, and open a compact custom editor to reorder and choose up to 12 watches. Hairline Ghost `Hide values` and `Edit` capsules sit above five circular swatches. The primary Share CTA is a white 49 pt button with 14 pt corners, black type, and a bare black share icon.
- **Wishlist discovery:** `WishlistDiscovery` owns `For you` recommendations, brand-tab filtering, and saved matching. Discovery cards live with Wishlist. `WishlistDetailView` is the pushed page.
- **Watch detail page:** `WatchDetailPage` in `DesignSystem/WatchDetailPage.swift` owns the pinned header, green stage, sheet, price, chart, and timeframe rail for Collection and Wishlist. Each screen supplies its header icons and the content below the chart. `WatchDetailRow` is the shared fact row.
- **Collection Log Wear card:** `LogWearCard` is a borderless 16 pt-radius card on the input surface with its soft shadow. A 56 pt cutout of the last worn watch leads, or the newest watch before the first wear. `What are you wearing?` (Inter Semibold 15 pt) sits over a caption: `Log your first wear`, `Last worn: <model>`, or `Today: <model>`. A 36 pt `buttonFill` capsule reads `Log Wear`. The whole card is one button with the tactile press, so the pill has no gradient, glow, or press of its own.
- **Worn today card:** once a wear is logged today, `LogWearTodayCard` replaces `LogWearCard`. A 64 pt wrist shot (or watch cutout) leads, then `What you got on today`, the watch name, and the note. `RotatingEmoji` swaps one emoji every 2 seconds at the trailing edge; Reduce Motion holds the first. It pauses while another tab or a pop-up hides the card. The whole card reopens Log Wear.
- **Log Wear flow:** `LogWearSheet` is a full-screen, 3-slide `CustomPopupOverlay` with a segmented progress bar. Slide 1 picks a watch from a 2-column studio grid. Slide 2 is a live camera with the `Align watch dial` reticle, library, white shutter, and `Skip` (`Keep` when a photo exists). Slide 3 previews the photo with `Retake`, then the description and `Post to Feed`. Its CTAs use the shared `PrimaryButton`. Posting starts unchecked and works while the Feed is locked. A posted wear shows `Posted to Feed`, and edits update that post. A second log on the same day edits that day's wear, and the button reads `Update today's wear`. Wear posts carry no rating.
- **Add Watch camera (Option 3 Minimalist Halide HUD):** camera-first, edge-to-edge live preview with a bottom gradient scrim. No rounded sheet, drag handle, or `Photograph the watch` title. Top-left bare `×`, top-right bare flash. Centered thin translucent reticle and `Align watch dial`. When on-device Vision finds a watch-sized subject, the reticle stroke turns emerald. White shutter (outer ring + inner disc, zero green), library thumbnail / icon, and one bare Search glyph (24 pt), with side icons aligned to the top-bar columns and 32 pt of space below. No mode rail and no watch artwork over the preview. Simulator has no camera, so it shows plain black and the shutter opens the photo library. In UI tests it scans a sample Submariner or the `-UITestScan` fixture. The Search stage puts a back chevron left of the field and a bare `plus` right of it for manual entry, with no `×`. Identifying leads to Result Reveal, then Confirm Watch.
- **Scan identify:** `ScanSceneView` is one page from the shutter to the price, always on the green stage, in Light mode too. The photo sits in a round lens inside 60 minute marks that light in order and slow down until the answer arrives. `found` shows the maker and model in Instrument Serif and waits for a tap on `See what it’s worth`; `price` follows. The lens opens into the whole watch when a clean picture is ready, and stays when it is not. Questions and choices use the same page. See `docs/decisions/0096-scan-lens-and-a-page-for-the-name.md`. On the found page the maker and model share one font, size, and color, and the supporting lines are all 17 pt. The watch and its words sit as one group in the middle of the room above the buttons. The status line under the lens is 26 pt Inter Medium (`scanStatus`) with three dots that fade in turn; the old line leaves before the next one rises (`Motion.scanWords`). The main button and the link under it keep their place on both pages. The marks never fill before the answer, and pause while a question waits. Each mark clicks softly and each fifth one firmer, the last marks click fast, and the find lands with a heavy thud; a picture that opens later gets a medium one. The photo drifts to 108% and back in the lens, and the open watch hovers 5 pt and turns 7° each way; Reduce Motion keeps both still. The price counts up once from 60% of its value. Onboarding keeps its single sample page (`WatchScanResultView`) with labels. A person's own photo keeps clear of the screen edges and the close button. With no estimate, the page says `No estimate yet`. A price with no known version reads `Estimated from similar watches` with the range as its headline at 38 pt and the typical asking price as a small caption, because one large number would look more certain than it is. When the estimate carries a sample count, a caption reads `based on N listings`. `ScanDetailsTray` opens with the reason for a match. When `watch_models.fun_fact` is set, that curated sentence sits on the found page. A `Details and corrections` link sits under `Continue` and opens `ScanDetailsTray` with `Know the reference?`, the price report, and `Not the right watch?`. A typed reference swaps in that version's own price, which reads `Estimate for <reference>`. Until it arrives, or when there is none, the price from similar watches stays and one caption line says so. The app never says a watch is a version it guessed. When too few listings match the dial color, a caption says `Too few match your color, so other colors count too.` The report link, `How we got this price` or `Why is there no price?`, opens `PriceReportTray`: what we read, where we looked, and each listing that counted or was left out, with the reason in words. A guessed version may appear there as a search, labelled as a guess. A quiet `Not the right watch?` under `See what it’s worth` opens Search. Accessibility text sizes drop the labels, and the page scrolls when it does not fit. Scan result heroes use `.scaledToFit()` so tall watches such as Reverso keep the full dial, case, and strap. A price more than 30 days old adds its date to the source line: `Based on asking prices at ebay.com on Mar 5, 2026.`
- **Prices found online:** the value reads `Estimate` over an `Asking prices` range, with `PriceSourceLinks` under it: one caption sentence with an underlined accent link per site. Watch Detail repeats the links above its rows. While the search runs, the value reads `Looking for a price` and nothing blocks saving. A search that finds too little reads `No estimate yet`, never a guess.
- **Scan prompts and choices:** `ScanPromptView` and `ScanChooseView` keep the collector's photo on the green stage, 28 pt corners at reticle size, above a sheet with one 28 pt title and at most one sentence. `ScanPrompt` owns the words. A glare or blur prompt appears before any upload, with `Retake photo` and `Use it anyway`. An unknown watch, no connection, a used-up day, and a server error each say what happened and offer `Search by name` and `Enter it by hand`. A choice shows two or three rows, each with our cutout of that watch (or the maker's mark) and a one-line difference; one tap answers, and `None of these` opens Search.
- **Scan questions:** `ScanQuestionCard` uses the same page. One question is the title and each option is a full-width row. The last row splits in two: `Type it` and a quiet `Not sure`. One tap answers. `Type it` opens `ScanTypedAnswerTray`, an `EditTray` with one field and `Send`. The question about the back has no options; `Take a photo of it` opens `ScanBackCamera`, which shares the wrist shot camera and its library button. `Skip questions` is the Hairline Ghost footer. While the photo is read again, the title says `Taking another look` over a spinner. A choice shows `Help me decide` above `None of these` until questions have run once.
- **Caseback request:** when likely versions differ in price, the result page shows one caption and a Hairline Ghost `Add the caseback number` above `Details and corrections`. It goes once a reference is set, and a caption then says where that reference came from.
- **Reference tray:** an `EditTray` titled `Know the reference?` with one mono field, `Save`, and one caption that says where the number is and that the movement's number is a different one. Above the caption, likely references are mono Hairline Ghost chips; one tap fills the field. A Hairline Ghost `Read from caseback photo` button reads reference-like codes on the phone and adds them first, under `Found on photo & likely matches`.
- **Pass 4B / 5C messaging:** `UnreadBadgeDot`, `CollectorAvatar`, and `MessageComposerBar` live in `Primitives.swift`. Feed keeps a messages icon with a compact `accent` unread dot (`#006039` in Light, bright emerald in Dark). Message buttons stay a compact Hairline Ghost capsule (~32 pt) with a bare `bubble.left` icon and a `Message` label, never a green tint. Inbox rows use collector avatars, a single-line preview, and hairline separators. Threads are collector-to-collector: avatar, name, handle, rounded bubbles, conversation starters, tap-to-react emoji, and a white-with-shadow composer. Incoming bubbles stay left-aligned beside the avatar; outgoing bubbles stay right-aligned on the trailing edge. Turns sit 8 pt apart, and each timestamp tucks 4 pt under its bubble. Message lists hide the scroll indicator. The composer sits on the keyboard with no extra gap. Do not pin a watch context card on a new thread. If a thread already carries `watch_context`, `WatchContextCard` stays at the top of that conversation. The watch name uses the width left before the price and truncates only when that space runs out. Report reason rows show a bare SF Symbol beside each reason. A failed send keeps the bubble and offers `Couldn't send. Tap to retry.`
- **Selection:** onboarding choices take one tap. The selected state holds for 140 ms, then the step advances.
- **Paywall:** a goal-based title and one benefit line at the top of the green stage, five fanned watches (`WatchFan`), then a rounded sheet. Annual, Monthly, and Lifetime sit first so all three cards stay fully visible above the sticky trial CTA on iPhone 17 Pro and smaller phones. The connected, dated trial timeline sits under the cards on Annual. Each caption stays on one line, and the timeline keeps a clear gap above the sticky trial CTA on iPhone 16e and smaller phones. Nothing moves when the plan switches: `SteadyText` holds the height of the longest plan's text. Annual is the visual focus, pre-selected with a `Save 58%` pill on its top edge and `Billed $49.99/year` on one line. Monthly is a quiet `$9.99/mo` anchor beside Lifetime `$149.99`. A bare top-right `xmark` leads into the once-per-session rescue offer. `Start 7-day free trial` is the bottom CTA. The CTA shows a loading spinner while StoreKit is working, and a purchase error replaces the renewal line in that same footer slot. Renewal copy and `Restore Purchases · Terms · Privacy` sit under that CTA as compact 11 pt footer text. Copy talks about value, cost, and market tracking. Rescue starts wrapped: `Before you go`, a gift, and `Open it`. The opened offer sets `50% off` at 80 pt Instrument Serif Regular in `AppTheme.Gift.gold`, the one gold in the app. The whole offer stays on the dark stage with a cream ticket for the price. Its claim button is the one gold CTA, with dark ink. Onboarding steps use `stepTitle` (28 pt Inter SemiBold, left-aligned) with `Tracking.stepTitle` (-1.1). The paywall title and the rescue `Before you go` headline use `paywallHeadline` (32 pt Instrument Serif Regular) with `Tracking.paywallHeadline` (-0.4). Large text stacks the plans and the timeline so nothing leaves the screen.
- **Stage tags:** tags over the green stage use `AppTheme.StageTag`, solid white or mint with dark ink. Never set one in translucent green.
- **Onboarding pages:** `OnboardingShowcasePage` puts the headline and subtitle at the top left of the stage (`OnboardingStageHeader`), the visual in the middle, and the button at the bottom. Welcome is the one page with its headline in the bottom sheet, together with the Apple button. Confirm Watch and the paywall keep a sheet for details. Every onboarding page sits on the green stage, including questions, and is always dark. `primaryButtonKind` makes its main buttons white with black text; the same pages outside onboarding stay emerald.
- **Watch box:** the collection size question fills a walnut box (`AppTheme.WatchBox`) with dark slots, on the green stage.
- **Community cards:** a horizontal carousel with the next card peeking in, page dots, and one nudge. Do not stack cards.
- **Birth year page:** the headline ties the watch to the year in plain words. Under it, a mono year rolls back from today with ticks, then the watch lands with its name and one fact. Reduce Motion shows the year at once.
- **Size insight page:** a mono `Top 5.4%` over 100 plain circles, with one mint circle per percent. No controls and no watch art. One decimal, or two under 1%.
- **Price time page:** the headline gives the hours a year. A dial winds to them, over a mono lookup count and one line with the assumptions. No controls.
- **Goal plan page:** the headline, the favorite brand's watch, then three numbered rows that arrive one by one.
- **Scale answers:** years and price-check rows lead with a 26 pt dial that fills up the scale.
- **Ratings page:** a 64 pt mono score, five stage-ink stars that fill one at a time, and three review cards. Label samples on the cards and in the subtitle. Never present a sample as an App Store rating.
- **Empty Collection:** the full page always shows, with `$0`, a flat gray line where the chart goes and no caption, and `EmptyCollectionGuide`: a tappable `Start here` bubble whose arrow points up at the header `plus`. Never swap the page for a prompt.
- **Stage footer:** 24 pt under the main button. The paywall uses 8 pt because legal links sit below its button, and Confirm Watch uses 16 pt.
- **First-run tour:** `AppTourOverlay` dims the app at 72%, leaves one control lit with no ring, and puts a card on the roomier side. Mark a control with `tourTarget(_:)`. Four stops at most. The camera shows `Or search by name` until search is used once.
- **Rolling prices:** `WatchScanOdometer` rolls whole dollars. Cents never show mid-roll.
- **Accessibility markers:** never put `.accessibilityIdentifier` on a `Group`, `VStack`, `ZStack`, or `ScrollView` that wraps children with their own identifiers. Stage markers use `AccessibilityStageMarker`, a 1×1 sibling `Color.clear` element.
- **Reminders pop-up:** `A quiet note when values move` is a compact content-hugging card with a mini TimeBox alert preview, a one-sentence subtitle, `Enable reminders`, and `Not now`.
- **Comments:** root avatars are 32 pt and reply avatars 24 pt. Replies indent 44 pt so they line up with the text column above. Threads sit 24 pt apart and replies 16 pt apart (`AppTheme.Layout.comment*`). Name, handle, and time share one line; the body is Inter 15; Like, Reply, and a trailing `ellipsis` sit below with 44 pt targets. `@username` links use `accent`. No card, border, or divider wraps a comment.
- **Collector profile:** `CollectorIdentity` (72 pt avatar, name, handle, a quiet `Pro` label for paid Monthly, Annual, and Lifetime collectors, bio), then `CollectorStats`: 88 pt `surface` tiles with rank and posts over followers and following, beside a `Today` heading over a tall tile with today's watch. That tile uses one of five two-color gradients, fixed per reference (`AppTheme.TodayGradient`), and stays `surface` when empty. A wrist shot from today's wear fills the tile instead of the watch art. The tile matches the height of the two stat rows, and `Today` sits above it. It says `No wrist check today` when there is none. Watch grids use the standard neutral studio tile. `Follow` is a flat emerald button and turns into a Hairline Ghost `Following`, beside a Hairline Ghost `Message`. Editorial Rail `Collection`, `Wishlist`, and `Posts` follow. It never shows a price.
- **Collector watch:** `WatchDetailPage` with no price or chart. It names the owner's list, shows case size and movement, and has a heart that saves to your own Wishlist.
- **Profile tab:** a bare `gearshape` on its own row, then the same identity (including the quiet `Pro` label when the plan is paid) and tiles, with the collection total beside the name at 18 pt mono in `accent`, captioned `Collection value`. With no wear today, the tall tile says `Log a wrist check` and opens Log Wear, then a Hairline Ghost `Edit Profile`, and the same rail. Tiles add prices here, and each post row has a bare `ellipsis`.
- **Follow list:** Editorial Rail `Followers` and `Following` over `CollectorRowLabel` rows, each with a compact `Follow` or `Following` capsule.
- **Edit trays:** `EditTray` serves Edit Watch, Edit Profile, and Move to Collection. White tray, 28 pt top corners, a grab handle, title, and bare `xmark`. `TrayField` puts a 12 pt label inside a 14 pt radius box filled with `canvas`, with no shadow or border. Prices and references use mono. `TrayChip` is 36 pt for condition, box, papers, and note tags: a 1 pt outline at rest, Matte Chalk ink when selected. Fields scroll; `Save` stays pinned above the keyboard.
- **Profile picture:** an 88 pt circle at the top of Edit Profile with `Add photo` or `Change photo`, and a quiet `Remove photo`. Photos are center-cropped to a square. Other collectors keep their initial.
- **Settings:** `SettingsPage` + `SettingsRow` inside `GroupedSection` cards. Row icons use ink, not emerald. A chevron appears only when the row opens a page; a chosen option shows a check. Compact text actions in a row use `CompactGhostButton`.
- **Notifications:** 40 pt avatar, a semibold name with the action, the comment in muted text, the time, a 44 pt post thumbnail, and an `UnreadBadgeDot` in a reserved slot.
- **Feed sections:** Editorial Rail `For you` and `Following` under the Feed header.
- **Leaderboard:** a 168 pt card with `Your rank in the U.S.` at 44 pt mono over the `leaderboard-us-map` art (emerald and gold map, dark on the left for the text), then one white card per collector: rank badge, avatar, handle, a `watch.analog` glyph with the watch count under it, and the total. Ranks 1 to 3 tint the badge gold, silver, and bronze; the rest use soft green (`AppTheme.Leaderboard`). It is its own tab, `globe`, between Feed and Profile.
- **Compose:** full screen, titled `New post`. Three equal 76 pt source cards (`Gallery`, `Wrist shot`, `Pick a watch`) sit under a 220 pt preview once something is chosen. A chosen source turns its icon and label `accent`. Errors sit directly under their field with an exclamation glyph. The rating row starts as `Add a rating` with an outline star; a set rating fills the star.
- **Double tap to like:** an 84 pt heart fades in over the photo, settles, and fades out in 0.75 s: `accent` over a studio cutout, white over a photo. Reduce Motion drops the scale.
- **Post rating:** a 13 pt `star.fill` leads the mono score in `textPrimary`. Unrated posts show neither.
- **Collector Pass Tray:** locked Feed presents `Unlock the Feed` as a bottom-anchored custom tray, not a centered card. Server-backed posts still use this same locked preview and tray. The tray surface runs flush to the physical bottom edge and fills the home-indicator region; content keeps bottom safe-area padding so `Redeem a friend's code` sits above the indicator. The title and bare `×` share the top row; `Invite 3 collector friends to join TimeBox.` sits full-width on one line underneath. Dark surface is matte `#111212` with a 1 pt `rgba(255,255,255,0.08)` top rim; Light mode uses a crisp white surface. Three dashed invite slots sit in a pyramid: `Friend 2` left, `Friend 1` centered and 13 pt higher, `Friend 3` right. Slots fill apex-first. The invite code sits in a hairline row with a compact Hairline Ghost `Copy` pill. `Share invite` is a 48 pt white-on-ink CTA in Dark mode and inverted ink-on-white in Light mode. `Redeem a friend's code` stays a muted text action.

Style A icons are tactile 3D enamel and brushed metal. Keep their natural colors. Do not template-tint them into a flat SF Symbol.

## Admin dashboard

`apps/admin` is a private web surface, not an iOS screen. It still uses TimeBox type and color: Inter for language, JetBrains Mono for numbers, canvas `#F4F5F3`, accent `#006039`, sentence-case headers, and no nested bordered boxes. Sample screens must say `Sample data`. Do not import this web layout back into the iOS client.

## Do's and Don'ts

- Do read tokens from `AppTheme` and this file. Do not hard-code a second palette.
- Do keep resting cards and containers borderless. Selected cards may outline; Collection timeframes and sort use Editorial Rail underlines; Wishlist tabs use Matte Chalk. Hairline Ghost secondary buttons and unselected `TrayChip`s are the outlined exceptions.
- Do route primary CTAs through flat emerald buttons and secondary buttons through `HairlineGhostButtonStyle`. Collection `Log Wear` routes through `LogWearCard`. Center icon-plus-label pairs, keep text-only labels centered, and optically center icon-only glyphs.
- Do keep watch PNGs transparent and borderless, and scale row and card artwork so the watch reads as the subject.
- Do keep Style A icons in original enamel and metal color.
- Do pair press scale with the matching haptic.
- Do capture and read screenshots of changed screens before calling visual work done.
- Do keep every button icon bare, inputs white with a soft shadow, and Confirm Watch brand and model read-only after a match.
- Do say `No estimate yet` in Inter when a watch has no value, on every surface. Never show `$0` for an unknown value, and never count it as a loss.
- Do not name a watch the scan did not name. Say what happened and offer the next step.
- Do keep Annual selected with Monthly as the quiet paywall anchor, Wishlist cards left-aligned, and container accessibility markers on 1×1 siblings.
- Do present in-app modals with `CustomPopupOverlay`, open Add Watch on the full-bleed Halide camera HUD, group the Wishlist All tab by brand, and keep Messaging collector-to-collector.
- Don't present app surfaces with a native `.sheet` or `.fullScreenCover`.
- Don't pin a watch context card on a Messages thread, and don't put a green tint around Message buttons.
- Don't add hover-only affordances. This is a touch client.
- Don't nest cards, outline resting containers, or restyle a button with a one-off fill. Secondary buttons use the shared Hairline Ghost style. Collection and Wishlist grid cards may use a borderless studio tile behind a transparent watch PNG.
- Don't leave compact pills or circular icons on `.plain` with no press feedback.
- Don't use all-caps headers or eyebrow labels.
- Don't restore redundant chrome titles such as `Your first watch`, `Watch`, `Value over time`, or `Your Profile`.
- Don't put a circular well around any button icon. Show the bare glyph beside the label.
- Don't put `.accessibilityIdentifier` on a parent container that wraps child identifiers.
- Don't restore emerald pills on Collection timeframes, Collection sort, or Wishlist discovery tabs. Don't put a gradient, glow, or bevel on the Collection `Log Wear` pill.
- Don't tint input fields with the green secondary surface.
- Don't bring back the daily wear reminder, Profile `Total wears`, or a wear-history list. Wears are logged from Collection and counted on Watch Detail.
- Don't add a `plus` or a saved count to the Wishlist header. The heart saves, and the `Saved (N)` tab counts.
- Don't replace Inter with SF Pro or Helvetica, or JetBrains Mono with a proportional face, for money, except the Collection portfolio total, which uses Instrument Serif Regular.
- Don't animate tab switches, keyboard appearance, or other high-frequency actions.
- Don't use haptics on every frame or as a substitute for visible state.
- Don't import web, CSS, Tailwind, or hover patterns into this client.
- Don't show visible scroll bars on any `ScrollView` or `List`.

## Pre-Merge UI Critique

Run this pass on every UI PR before merge. It is a native design review: inspect the running simulator screens and the SwiftUI source. Score findings P0–P3. P0 blocks the task. P1 ships only after a fix. P2 and P3 can follow if named.

1. **Specificity.** Could an unrelated finance or marketplace app wear this screen unchanged? If yes, the work is unfinished. TimeBox should read as a collector instrument: tactile surfaces, real watches, real marks.
2. **Hierarchy.** Squint at the screenshot. The primary action, the hero value or watch, and the supporting group should still read in that order. One primary action per screen.
3. **Spacing rhythm.** Tight groups, generous separation. Same-role gaps use the spacing scale. Equal-height cells in a grid. No nested containers compensating for weak proximity.
4. **Contrast and appearance.** Check Light and Dark. Body text stays readable on canvas and surface. Accent green and emerald keep their roles. Selected borders remain the only card strokes. Hairline Ghost strokes stay 1 pt ink on secondary buttons.
5. **Type and copy.** Inter SemiBold for headers, Inter for the rest of the language, mono for numbers. Instrument Serif Regular only on the paywall headline, the Collection total, and scan watch names. Sentence case. Questions end with `?`. No eyebrows, no all-caps headers, no placeholder disclaimers. Long names truncate or scale instead of colliding with actions.
6. **Artwork and icons.** Transparent watches, Style A original rendering, square brand marks, SF Symbols aligned to their labels. No generic placeholder marks on marketplace or maker rows.
7. **States.** Empty, loading, error, disabled, selected, and capped-paywall states exist and keep the layout still. Loading labels must not shove neighboring controls.
8. **Touch feel.** Press feedback on pressables, 44 pt targets, interruptible transitions, Reduce Motion considered, haptics paired and restrained.
9. **Platform honesty.** Safe areas, edge-swipe back, system pickers and share sheets, custom pop-ups, and the custom floating tab bar behave as shipped. No web-shaped hover chrome, no reinvented back gesture.
10. **Zero slop.** No gradient text, decorative glass, decorative glow halos, identical icon-heading-body card grids as page structure, monospace used as costume, emoji standing in for icons (the decorative `RotatingEmoji` on the worn-today card is the one exception), or motion added only to look busy. Hairline Ghost stays flat, with no murky grey fill.

Verification still requires simulator screenshots. Read the images. A passing unit test does not prove hierarchy, contrast, or feel.
