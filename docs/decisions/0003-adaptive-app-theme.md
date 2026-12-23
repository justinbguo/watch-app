# 0003. Adaptive AppTheme, Helvetica type, and shared artwork

Date: 2026-12-20

## Status

Accepted

## Context

The Phase 1–4 client used a warm paper palette, serif titles, labeled system tabs, and hand-drawn watch faces. Later segments need a single design-system lever: Light and Dark appearance, a brand green, shared buttons, an icon-only tab bar, haptics, and artwork that can swap in bundled collectible images without rewriting every screen.

## Decision

- `AppTheme` is the source of truth for color, type, spacing, radius, motion, and tap targets. `Tokens` re-exports those values so existing screens keep compiling.
- Color tokens live in `Assets.xcassets` with Light and Dark appearances and follow the system setting. Semantic roles: canvas, elevated card, secondary surface, hairline, primary/secondary/tertiary text, positive/negative deltas.
- `#006039` fills primary buttons with white labels in both appearances. Light-mode accents use `#006039`. Dark mode uses emerald `#3DDC97` for icons, links, highlights, and positive deltas.
- Typography is Helvetica for headlines and body copy. Bold, semibold, and medium tokens use `Helvetica-Bold`; regular tokens use `Helvetica`. Pass 2A adds bundled JetBrains Mono for money, references, and hero balances. Section labels stay in sentence case. See `0007-pass-2a-design-foundation.md`. Current language type is Inter; see `0033-inter-typography.md`.
- Primary and secondary buttons use a 54 pt minimum height, generous padding, press-scale feedback, and disabled/loading states.
- The main tabs use `FloatingIconTabBar`: icon-only, floating pill, adaptive accent for the selected icon, VoiceOver labels, and identifiers `tab-collection`, `tab-wishlist`, `tab-feed`, `tab-profile`.
- `Haptics` exposes `selection()`, `lightImpact()`, `mediumImpact()`, and `success()`, and no-ops during tests.
- `WatchArtworkView` is the only watch thumbnail/hero component. It looks up `watch-<normalized-slug>` (and related reference/style names) in `Assets.xcassets` and falls back to a minimal placeholder when the image is not bundled yet.

## Consequences

- Later visual work can change tokens, button chrome, or artwork assets without rewriting feature screens.
- UI tests select tabs by `tab-*` identifiers because the floating bar is not a system `UITabBar`.
- `WatchAppTests` grows by `WatchArtworkAssetTests` (slug normalization, candidate asset names, haptics disabled in tests).
