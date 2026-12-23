# 0036. Feed Collector Pass Tray

Date: 2026-12-23

## Status

Accepted

## Context

Locked Feed used a centered compact invite card with a muddy surface, a neon `N of 3 friends joined` line, a giant Copy Invite Code button, and three numbered slots in left-to-right order. Collectors asked for a bottom tray with a pyramid of friend slots, Friend 1 in the center and slightly elevated.

## Decision

- Present the locked Feed invite gate as `CustomPopupOverlay` style `.tray`: a bottom-anchored custom tray, not a native sheet and not a centered card.
- Keep the three-post preview. After the collector scrolls past post 3, the tray slides up over a soft dim so Feed posts stay visible. A hidden Feed tab still never presents the tray.
- Use a neutral matte surface (`#111212` Dark, white Light), 28 pt top corners, a 1 pt top hairline, and no grabber.
- Title the tray `Unlock the Feed` with subtitle `Invite 3 collector friends to join TimeBox.` Drop the neon progress line.
- Arrange invite slots as a pyramid: Friend 2 left, Friend 1 center and 13 pt higher, Friend 3 right. Fill joined slots apex-first.
- Put the invite code in a hairline row with a compact Hairline Ghost `Copy` pill. Primary action is `Share invite`. Secondary action is muted `Redeem a friend's code`.
- Keep redeem, copy, share, and close identifiers so existing Feed journeys still drive the gate.

## Consequences

- `WatchAppTests` grows from 178 to 181 with pyramid order, fill progression, and tray token coverage.
- `WatchAppUITests` stays at 23. Gate journeys now land on `Unlock the Feed` and the Friend 1 / 2 / 3 labels.
- Later Feed work must keep the tray bottom-anchored and the Friend 1 apex centered.
