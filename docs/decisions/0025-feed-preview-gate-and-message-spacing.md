# 0025. Feed preview gate and Messages thread spacing

Date: 2026-12-22

## Status

Accepted

## Context

A physical iPhone 17 walkthrough found two Social/Feed defects. Locked Feed opened on a full-screen invite card, so collectors never saw the wrist-shot posts that make the feed worth unlocking. In Messages, outgoing bubbles sat near the horizontal center, and the gaps between turns and timestamps felt loose.

## Decision

- Seed sample collector posts even while Feed is locked. Compose stays locked until three friends join.
- Let a locked collector scroll the first three posts (`FeedPreviewGate.previewPostLimit == 3`). Below that, show a blurred teaser of the next post and fade in a compact invite overlay. The preview stack is a `LazyVStack`, and a hidden Feed tab never presents that overlay or hides `FloatingIconTabBar`.
- The overlay hugs its content, uses `CustomPopupOverlay`, and keeps a close `×`. Dismissing it returns the collector to the preview; scrolling past post 3 presents it again. Unlocking removes the gate.
- Incoming message bubbles stay left-aligned beside the collector avatar. Outgoing bubbles stay right-aligned with a 48 pt opposite gutter. Turns use 8 pt spacing, and timestamps sit 4 pt under the bubble.

## Consequences

- `WatchAppTests` grows from 133 to 138 with preview-limit, teaser, overlay, and locked-seed coverage in `FeedProfileServiceTests`.
- UI journeys that used to land on the invite card now open the preview feed and scroll to the overlay.
