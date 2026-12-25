# 0019. Soft Enamel Bevel buttons

Date: 2026-12-21

## Status

Accepted. Secondary porcelain buttons are superseded by `0034-hairline-ghost-secondary-buttons.md`. Primary buttons are superseded by the flat buttons in `0052-own-posts-follows-and-profile.md`.

## Context

TimeBox buttons used a flat `#006039` fill, a tactile card lip on secondary actions, and `.plain` filter pills with no press feedback. Compact header pills, circular icons, and the floating tab bar each carried their own padding, shadows, and icon alignment. Collectors asked for a physically pressable control language that stays clean in Light and Dark mode.

## Decision

- Make Soft Enamel Bevel the canonical button and interactive-control language.
- Keep runtime tokens in `AppTheme.SoftEnamel` and the shared styles in `Components.swift`: `SoftEnamelButtonStyle`, `SoftEnamelFill`, `SoftEnamelLabel`, and `SoftEnamelGlyph`.
- Use emerald enamel (`#0D7A4E` → `#005130`, Dark `#14945E` → `#006039`) for primary CTAs, compact header pills, selected filter pills, the send circle, and the selected tab capsule.
- Use porcelain enamel for secondary buttons, unselected pills, circular icon buttons, and the floating tab capsule. Destructive secondary actions keep porcelain geometry with a crimson well and label.
- Cover icon-plus-label, text-only, and icon-only configurations. Center the well-and-label pair as one unit. Optically nudge asymmetric SF Symbols without moving the 44 pt hit target.
- Give `CompactFilterPill` and `FloatingIconTabBar` real press feedback. Keep resting cards borderless. Treat the enamel top rim as a specular highlight, not a container stroke.

## Consequences

- Every button family shares one source of truth for sheen, press settle, glow, icon wells, and optical alignment.
- Existing accessibility identifiers stay in place so `WatchAppUITests` keep their selectors.
- `SoftEnamelButtonTests` lock the enamel tokens, hit-target metrics, content configurations, and optical offsets.
