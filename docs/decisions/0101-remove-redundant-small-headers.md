# 0101: Remove redundant small headers

Status: Accepted
Date: 2027-01-01

## Decision

Honor the preference for fewer small headers throughout the app. Lead directly with the useful content. Remove Identification / Price estimate from scan results, Your collection and the generic confirmation subtitle, Added to your collection from Saved, TimeBox membership from the paywall, and Collection value above the main portfolio balance. Remove the duplicate Start here line from the empty Add guide and generic Plan / Account / Sign in / Preferences headings from Settings. Keep the cards' grouping and spacing.

Delete `GalleryEyebrow` and its unused typography token rather than leaving a reusable way to reintroduce these labels. Scan identities keep horizontal clearance for Close, with no empty header-height spacer. Existing action identifiers, state transitions and analytics remain unchanged.

Keep labels that carry necessary information: purchase-price and condition inputs, collection-value captions on profiles and saved totals, fact names, sample/demo disclosures, camera progress and the debug-only Tester controls group. Ordinary page and tray titles remain.

## Verification

Run `WatchAppTests`, core-screen captures, scan identification/pricing/save, free-price paywall dismissal/save, and the accessibility scan/paywall journey. Inspect Light and Dark screenshots for balanced spacing and close-button collisions; inspect large text for wrapping and reachable actions. No new dependency, backend or analytics event is needed for this presentation-only change.
