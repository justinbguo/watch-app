# 0040. Collection Add Watch uses Brushed Steel

Date: 2026-12-24

## Status

Superseded by 0045

## Context

Collection's `Add Watch` used the emerald Soft Enamel Bevel. Beside the chart and the watch rows, the solid green bar was the loudest control on the screen. Six directions were mocked in the conversation. The collector chose Option 5, Brushed Steel: a quiet metallic surface that lets the portfolio chart and watches lead.

## Decision

- Add `AppTheme.BrushedSteel` tokens: satin gradient `#FBFBF9` → `#ECEFE9` (Light) and `#25302A` → `#19221D` (Dark), pressed stops, a 14 pt corner, a 1 pt edge, and a 1 pt top highlight.
- Add `BrushedSteelFill` and `BrushedSteelButtonStyle` in `Components.swift`. Press uses `AppTheme.SoftEnamel.pressedScale` and `AppTheme.Motion.press`.
- `AddWatchActionBar` uses the steel style with a `textPrimary` label and a `Color.accent` `plus`.
- Keep Soft Enamel Bevel on every other primary CTA. Collection `Add Watch` is the only exception.
- Keep the `collection-add` identifier and the idle shimmer. Only the surface changes.

## Consequences

- The Collection `Add Watch` button is no longer emerald. Reserve emerald for the other primary CTAs.
- The steel edge is an outlined control in the same way as Hairline Ghost. `DESIGN.md` names it as an exception to the borderless-resting-container rule.
- Screenshots of the Collection screen in Light and Dark show the steel bar beside the Hairline Ghost `Share`.
- `WatchAppTests` grows from 187 to 190 with `BrushedSteelButtonTests`.
