# 0012. Brand name TimeBox

Date: 2026-12-21

## Status

Accepted

## Context

The shipping iOS client used the working titles `Watch App` and `WatchApp` on the home screen, in permission prompts, and in collector-facing copy. Those strings were placeholders from the scaffold. The product needs a stable public name for the home-screen icon, onboarding, paywall legal copy, invites, and App Store metadata.

Internal Swift module, Xcode target, test target, scheme, and bundle identifiers already wire CI (`WatchApp`, `WatchAppTests`, `WatchAppUITests`, `app.watchcollection.WatchApp`). Renaming those would thrash the generated project, GitHub Actions, and `@testable import` lines without changing what collectors see.

## Decision

- Official product name: **TimeBox**.
- Full App Store listing name: **TimeBox: Collection Tracker**.
- Home-screen display name (`CFBundleDisplayName` / `INFOPLIST_KEY_CFBundleDisplayName`): `TimeBox`.
- User-facing copy uses `TimeBox`. Use `TimeBox: Collection Tracker` where a full title plus listing subtitle belongs, such as README, product brief, and App Store metadata.
- Keep internal names stable: Swift module `WatchApp`, targets `WatchApp` / `WatchAppTests` / `WatchAppUITests`, scheme `WatchApp`, bundle IDs, `LocalWatchAppService`, and the on-device store directory.

## Consequences

- Collectors see `TimeBox` under the icon and in onboarding, invites, settings, and legal sheets.
- `WatchAppTests` CI, imports, and generated Xcode project names stay unchanged.
- Living docs (`DESIGN.md`, `README.md`, `docs/brief.md`, `AGENTS.md`, `CLAUDE.md`, and `.cursor/rules/watchapp-design-and-engineering.mdc`) use the official product name.
