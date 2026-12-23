# 0034. Hairline Ghost secondary buttons

Date: 2026-12-23

## Status

Accepted

## Context

Soft Enamel porcelain secondary buttons still read as filled chrome beside emerald primary CTAs. Collectors picked Option 2 Hairline Ghost: a quiet outlined secondary that keeps emerald enamel reserved for primary actions.

## Decision

- Keep Soft Enamel Bevel for primary CTAs (`+ Add Watch`, submit, confirm, trial) and compact header pills.
- Make Option 2 Hairline Ghost the canonical secondary button style. Tokens live on `AppTheme.HairlineGhost`. Shared chrome lives in `HairlineGhostButtonStyle`, `HairlineGhostFill`, and `HairlineGhostLabel`.
- Fill is near-transparent (`Color.black.opacity(0.02)` Light, `Color.white.opacity(0.02)` Dark). Stroke is a 1 pt ink hairline (`0.14` opacity). Standard secondary buttons use a 12 pt continuous rounded rectangle. Feed `Message` uses a compact capsule about 32 pt tall.
- Labels use Inter Medium. Dark mode ink is `#E6EAE7`. Icons stay bare SF Symbols with no circular well.
- Pressed state uses `0.75` opacity and a `0.06` press tint, with no bounce.
- Destructive tertiary actions such as Watch Detail `Remove from collection` stay borderless muted red text with a bare trash icon.
- Share Collection keeps the white-and-black Share CTA. `Hide values` and `Edit` use Hairline Ghost capsules whose ink follows the poster backdrop.
- This decision supersedes the porcelain secondary-button choice in `0019-soft-enamel-bevel-buttons.md`.

## Consequences

- `SecondaryButton`, Collection `Share`, Feed `Message`, Watch Detail `Edit`, Wishlist `Move to Collection`, Add Watch `Search` / `Browse`, catalog utility buttons, Profile tester actions, paywall `Continue free`, and reminder `Not now` share one secondary source of truth.
- Existing accessibility identifiers stay in place so `WatchAppUITests` keep their selectors.
- `HairlineGhostButtonTests` lock the Hairline Ghost tokens, shapes, press physics, and bare-icon labels.
- `WatchAppTests` grows from 167 to 172 with Hairline Ghost coverage; studio-tile proportion coverage later brings the suite to 175. See `0035-portrait-square-watch-card-tiles.md`.
