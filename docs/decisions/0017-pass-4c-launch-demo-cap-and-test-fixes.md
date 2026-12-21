# 0017. Pass 4C launch logo, demo cap, and verification fixes

Date: 2026-12-21

## Status

Accepted

## Context

Simulator verification of Pass 4A and Pass 4B on iPhone 17 Pro found five defects. `UILaunchScreen` treated the unscaled 512 px `LaunchLogo` as 512 pt, cropped the Soft Tuck cube, and ghosted a second logo behind the 168 pt `SplashOverlay`. A Free demo collection of three sample watches tripped the 3-watch cap, so `Add Watch` opened the paywall before a collector owned a real piece. `message-thread` on the outer thread container swallowed `message-watch-context`. UI tests tapped `brand-tab-Grand-Seiko` while that tab sat off the right edge of the brand scroller. Profile labeled an empty collection `Sample data`, and catalog / list titles gave up width before the trailing price.

## Decision

- Ship `LaunchLogo` as 168 / 336 / 504 px `@1x` `@2x` `@3x` assets so `UILaunchScreen` and `SplashOverlay` both draw the cube at `AppTheme.Layout.splashLogo` (168 pt). Hold the overlay at that size, then fade.
- Treat a demo collection as sample data. `SampleWatchCatalog.isDemoCollection` is the shared check. Demo watches do not count toward the Free cap. The first owned add or Wishlist move replaces the demo watches and clears `usedDemoCollection`. Three owned watches still open the Free paywall.
- Keep `message-thread` on a containing accessibility element so `message-watch-context` stays queryable.
- UI tests swipe `brand-segment-tabs` until the requested brand tab is hittable.
- Hide the Profile `Sample data` subtitle when the collection has 0 watches. Give watch-row titles flexible width and keep trailing prices `fixedSize`.

## Consequences

- Cold start no longer crops or doubles the Soft Tuck cube.
- Explore Demo Collection can open Add Watch without a paywall. Free-cap UI tests seed three owned watches through the catalog.
- `WatchAppTests` grows to 106 with demo-cap replacement coverage and a LaunchLogo point-size check. `WatchAppUITests` stays at 18 journeys.
