# 0013. Pass 3C: Simulator verification fixes

Date: 2026-12-21

## Status

Accepted

## Context

Light and Dark iPhone Simulator verification of `main` (`696c784`) found interaction bugs, visual clipping, and stale accessibility routing. Wishlist catalog rows presented a nested sheet from an already-presented add sheet, so the tap never reached target price and notes. Profile put `profile-membership-copy` on the membership `HStack`, which overrode the child Upgrade button identifier, and Edit Profile presentation lived on a single boolean sheet inside the tab `NavigationStack`. Feed Compose left Publish at the bottom of the scroll view, under the software keyboard. Annual plan labels truncated beside the Save 50% pill, the onboarding hook clipped the second feature card behind Get Started, the rescue paywall title scrolled under the status bar, Collection and Profile last rows sat behind `FloatingIconTabBar`, and personalizing queries raced a 900 ms UI-test hold.

## Decision

- Wishlist add stays in one sheet. Catalog selection advances `WishlistAddFlow.Step` to `.catalogDetails` and shows target price and notes in place. The picker title is `Add to Wishlist`. Nested catalog-detail sheets are gone.
- Profile presents Edit Profile through a single `.sheet(item:)` route (`ProfilePresentedSheet`). `profile-membership-copy` lives on the plan label. `profile-upgrade` stays on the Upgrade button. Grouped rows no longer default an accessibility identifier to their title.
- Compose keeps `feed-compose-publish` in a bottom `safeAreaInset` bar that rises with the keyboard, and the form uses interactive keyboard dismissal.
- Paywall plan names use `fixedSize` and stay untruncated beside Save 50%. The hook scrolls under a pinned Get Started inset. Rescue pins its close header above the scroll view so `A welcome gift for your collection` stays below the status bar. Collection and Profile scroll content keep `AppTheme.Layout.tabBarClearance` above the floating tab bar.
- Personalizing exposes `personalizing-title` with the visible label `Personalizing your experience`. `-UITestMode` holds the slide for about 1.6 seconds.

## Consequences

- `WatchAppTests` grows to 89 with wishlist step routing and Profile sheet routing coverage.
- `WatchAppUITests` queries `personalizing-title`, `Add to Wishlist`, hittable `profile-upgrade` / `feed-compose-publish`, and the untruncated `Annual` label.
