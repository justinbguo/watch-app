# 0018. Pass 4D splash alignment and brand-tab scroll

Date: 2026-12-21

## Status

Accepted

## Context

Pass 4C scaled `LaunchLogo` so `UILaunchScreen` and `SplashOverlay` share a 168 pt cube. Simulator verification on iPhone 17 Pro still showed a one-frame double logo: `UILaunchScreen` centers the cube on the full screen (`UIImageRespectsSafeAreaInsets` is false), while `SplashOverlay` centered `Image("LaunchLogo")` in the safe area. Unequal top and bottom insets shifted the overlay cube down by about 14 pt. Three Grand Seiko `WatchAppUITests` also failed in `tapBrandTab` because `tab.isHittable` on an off-screen horizontal `ScrollView` child throws `Activation point invalid` before any swipe runs.

## Decision

- Wrap the splash background and `LaunchLogo` in one container that fills the overlay and ignores safe area, so the 168 pt cube centers on the same full-screen bounds as `UILaunchScreen`.
- Drive `tapBrandTab` from frames. Treat a tab as on-strip when its frame is non-empty and sits inside `brand-segment-tabs` with a 4 pt inset. While the tab sits to the right of that strip, drag the strip from 80% to 20% of its width, up to 6 times, then tap.

## Consequences

- Cold start crossfades one cube with no vertical jump.
- Grand Seiko catalog journeys scroll the brand strip without querying hittability off-screen.
- `WatchAppTests` stays at 106. `WatchAppUITests` stays at 18 journeys.
