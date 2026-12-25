# 0048. Compose sources, optional rating, and double tap to like

Date: 2026-12-24

## Status

Accepted. Replaces the Compose layout from Phase 3.

## Context

Compose preselected the first collection watch, always sent a rating, and listed watches below the caption. Wishlist watches could not be posted. The missing-caption error sat under the watch list, out of view.

## Decision

- Compose is full screen, so the wrist camera runs edge to edge and a stray drag cannot discard a draft.
- Three sources: `Gallery`, `Wrist shot`, and `Pick a watch` (Collection or Wishlist). Nothing is preselected. A photo and a watch can be combined; the photo shows and the watch names the post.
- A post needs a photo or a watch, and a caption. Each error sits under the field it is about.
- The rating starts off. `Add a rating` shows the slider, and `×` removes it. Ratings carry a star in Compose and on posts.
- A double tap on a post's photo likes it and never unlikes. A single tap still opens the post, after the system double-tap delay.
- Log Wear and Compose share `WristShotCameraPreview`, `WristShotCameraHUD`, and `SelectableWatchCard`.

## Consequences

- `feed_posts.wishlist_item_id` is now written. The column already existed, so there is no migration.
- `take_posted` events carry `subject`: `collection`, `wishlist`, or `none`.
- Post cards are not SwiftUI `Button`s on the photo, because a `Button` fires on the first of two taps. VoiceOver keeps a button trait and an open action.
