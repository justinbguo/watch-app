# 0024. Onboarding layout containment, brand tiles, and marketplace marks

Date: 2026-12-22

## Status

Accepted

## Context

A physical iPhone 17 walkthrough found several onboarding layout defects. The welcome showcase strip used five fixed 72 pt watches and overflowed the viewport, which clipped the headline, cards, and Get Started button. `WatchArtworkView` hero presentation also forced every hero to at least 248 pt, so the welcome Submariner ignored its compact size and crowded the status bar. Favorite-brand cards were tall with 12 pt names. Collecting-years reused one calendar icon. The buy-location title could crush when eight marketplace rows shared the screen with Continue. The eBay mark was a monochrome red wordmark.

## Decision

- Welcome showcase thumbs share leftover width. The hero respects the caller's size and the top safe area.
- `AppTheme.Space.screenHorizontal` is the canonical screen inset.
- Question, brand-picker, social-proof, and validation titles sit outside the options `ScrollView` with `fixedSize` and `layoutPriority(1)`. Continue sits on an opaque footer.
- Favorite-brand tiles use a 56 pt mark, 16 pt semibold name, and a 104 pt card.
- Collecting-years and price-check options each keep a distinct Style A icon.
- The eBay mark ships as the official multicolor wordmark in Light and Dark.

## Consequences

- `WatchArtworkView` hero height now follows the requested size. Watch Detail and Wishlist Detail still pass `watchDetailHero` (248 pt).
- `WatchAppTests` grows from 130 to 133 with showcase-width, brand-tile, and unique-icon coverage.
