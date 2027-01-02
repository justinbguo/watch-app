---
name: swiftui-design-craft
description: Additive SwiftUI craft for TimeBox screens and components. Use before editing or creating any SwiftUI screen or component, and during pre-merge Simulator screenshot and motion critique. DESIGN.md always wins.
---

# SwiftUI design craft

**Precedence.** `DESIGN.md` and `.cursor/rules/watchapp-design-and-engineering.mdc` always take precedence over this skill and any external design reference. If a rule here disagrees with those files, follow TimeBox.

## When to use

Read this before editing or creating any SwiftUI screen or component under `apps/ios/WatchApp/`.

During pre-merge Simulator screenshot and motion critique, run the existing pass in `DESIGN.md` (Pre-Merge UI Critique). Do not invent a second checklist. Capture the changed screens and read the images. A unit test does not prove hierarchy, contrast, or feel.

This skill adds native craft that TimeBox has not already locked. It does not restyle tokens, chrome, or product surfaces. Do not import web, CSS, Tailwind, or hover patterns.

## Before you edit

1. Read `DESIGN.md` and the always-applied design rule. Confirm the screen's locked chrome: Collection has no title, Profile has no `Your Profile` title, modals use `CustomPopupOverlay`, compact cards hug their content, Share Collection and the Add Watch camera HUD use the full-screen overlay, Collection filters use Editorial Rail, Wishlist tabs use Matte Chalk, primary buttons use flat emerald buttons, secondary buttons use the shared neutral stone/charcoal fill, and every button icon stays bare.
2. Open the neighboring screen or shared primitive that already works. Reuse its tokens and components. A different preference is a poor reason to restyle a consistent surface.
3. Name the primary action, the states the screen can reach, and whether motion is feedback, continuity, or a rare delight moment.
4. If a source principle below conflicts with TimeBox, use the Resolved conflicts table. Do not "split the difference."

## Layout stability and spacing

- Keep neighboring views still when a label, count, or icon changes. Watch Cancel, trailing values, and adjacent pills while a control updates.
- Reserve fixed slots for loading and updating labels. Stack idle and pending copy in one grid cell, or give the slot a minimum width from the longest expected string.
- Compact changing numbers use JetBrains Mono tabular digits; hero values use Inter except the Collection total, which uses Instrument Serif. Reserve the widest expected format when a count can gain a digit (`9` to `10`, `$999` to `$1,000`).
- Group tightly inside clusters. Leave generous separation between clusters. Put more space above a heading than below it. Use `AppTheme.Space`. Same-role gaps share one token.
- When two rounded shapes sit close with an even inset, keep them concentric: `outer ≈ inner + padding`. Prefer `RoundedRectangle(..., style: .continuous)`.
- Skip concentric math when the inset is larger than about 24 pt or uneven. Choose each radius on its own.
- Balance headings so a single word does not sit alone on the last line. Check the wrap at phone width and at large Dynamic Type.
- Long names truncate or scale. Keep the text someone needs to tell two items apart. Actions stay visible; the flexible text column shrinks first.
- Do not nest containers to fake grouping. Proximity comes first. Hairlines divide grouped rows; they are not card borders.
- Hide visible scroll indicators on every `ScrollView` and `List` with `.scrollIndicators(.hidden)`.

## Motion and interaction feel

- Use `AppTheme.Motion` (`snappy`, `morph`, `reveal`). Default settle has no bounce. Prefer interruptible springs over fixed timelines.
- A second tap must reverse from the current on-screen value. Do not lock input during a transition. Do not wait for an exit to finish before accepting the next action.
- Exit faster and subtler than enter. Never ease-in. Enter and exit with ease-out; on-screen morphs may use ease-in-out.
- Press scale is `0.98` on buttons and `0.97` on cards. Feedback lands on press-in. The action commits on press-out.
- Disabled and loading controls do not press-scale. Unavailable controls use the disabled opacity; loading keeps full contrast and readable action copy beside a spinner while blocking repeat taps.
- Never scale in from `0`. Start at `0.95`–`0.97` with opacity if a surface must scale in.
- Popovers scale from their trigger. Centered `CustomPopupOverlay` pop-ups stay centered.
- Drag-down dismiss considers flick velocity, not distance alone. Past a boundary, apply gradual resistance instead of a hard stop.
- Bounce only when the gesture carried momentum, such as a flick or drag release.
- Stagger only rare first-run or celebratory moments, at `30`–`80` ms per step. Never stagger routine screens or lists. Never block taps while a stagger plays.
- Animate contextual icon swaps inside a fixed slot: opacity plus a slight scale. A tiny blur is allowed only on rare icon swaps. Never use decorative glass.
- Never show success before the action succeeds. Never hold a finished action open just to finish an animation.
- High-frequency actions stay immediate: tab switches, scrolling, keyboard appearance, and repeated list navigation. Do not animate them.
- Animate `scale`, `opacity`, and offset. Do not animate layout width, height, or padding for decoration.
- Pair haptics with the visual on the same frame through `Haptics`. One event per semantic commit. No haptic-only feedback.

## Visual polish and accessibility

- Match SF Symbol weight to adjacent label text. Regular labels take a lighter symbol; headlines take semibold.
- Pair outline at rest with filled when active. Keep the same silhouette and slot size so selection does not resize the control.
- Optically center asymmetric SF Symbols with `ButtonGlyph.opticalOffset(for:)`. Nudge the glyph; leave the 44 pt hit area still.
- Body contrast is at least 4.5:1. Large text is at least 3:1. Check Light and Dark. Never put gray secondary text on a colored surface.
- Use soft offset shadows only. No hard offset shadows, no zero-offset colored halos, no one-sided accent bars.
- Keep 44 pt minimum tap targets. If a glyph is smaller than 44 pt, expand the hit area; do not grow the mark just to fill the target.
- Respect safe areas and edge-swipe back. Do not overlay or disable the left-edge back gesture. Do not invent a back gesture.
- Reduced Motion means gentler transitions, not broken states. Keep opacity and color that explain state; drop large slides, parallax, and overshoot. `AppTheme.Motion.resolved` already shortens motion when Reduce Motion is on.
- Verify in Simulator across Light, Dark, large Dynamic Type, long names, and slowed-down animations. Replay the interaction, reverse it mid-flight, and inspect the Reduce Motion path.
- Icon-only controls keep an accessibility label. Decorative artwork stays hidden from VoiceOver. Do not rely on color alone to carry state.

## Copy and states

- Complete every state: empty, loading, error, populated. Also cover disabled, selected, and capped-paywall where the screen can reach them.
- Loading labels must not shove neighboring controls. A first load, a slow load, an empty result, and a failure each resolve to a distinct state.
- Errors name the problem and how to fix it. Keep entered data. Do not expose internal codes as the primary message.
- Empty states say what belongs there and offer the add action. Distinguish first use from no results when both can happen.
- Buttons name the outcome. Keep TimeBox nouns: Collection, Wishlist, Feed, Messages, Profile, Move to Collection.
- Replace one-offs with shared `DesignSystem` primitives. Remove duplication created during polish. Do not leave unused identifiers or leftover layout hacks.

## Before you call it done

- The layout stays still when labels, counts, and icons change.
- Press, pop-up, and drag-dismiss motion uses `AppTheme.Motion` and can be interrupted.
- Light, Dark, large Dynamic Type, and long names still read. Tap targets stay 44 pt.
- Empty, loading, error, and populated states exist, and errors say how to recover.
- Shared primitives replaced any one-off chrome added during polish.
- The `DESIGN.md` pre-merge critique ran against Simulator screenshots. This skill does not replace that pass.

## Resolved conflicts

| External default | TimeBox winner |
| --- | --- |
| Native `.sheet` / `.fullScreenCover` (Impeccable iOS) | `CustomPopupOverlay` only. Keep `ShareLink`, `PhotosPicker`, alerts, and confirmation dialogs only where iOS requires the system surface. |
| System tab bar / large collapsing titles (Impeccable iOS) | `FloatingIconTabBar`, tight headers, no Collection or Profile title, no collapsing portfolio header. |
| SF Pro / semantic system colors (Impeccable iOS) | Inter titles/watch names/reading/controls, Instrument Serif only for Collection total and paywall headlines/offer, JetBrains Mono compact evidence/references, and `AppTheme` adaptive tokens. |
| 1 px resting border/shadow ring and input borders (Jakub) | Zero resting card borders. `tactileCard` / `tactileOption` use surface contrast, a bottom lip, and a soft shadow. Inputs use white-with-shadow `watchInputField()`. Default secondary buttons are borderless stone/charcoal. Custom poster ink controls retain their backdrop-aware stroke. |
| Icon wells / circular icon badges on labeled buttons | Bare SF Symbol beside the label on every button. No circular well around the glyph. |
| 1 px image outlines (Jakub) | Never outline transparent watch PNG cutouts. |
| Bounce 0.1–0.3 / 100–160 ms press / CSS curves (Emil) | Shipped `AppTheme.Motion` springs (`snappy` / `morph` / `reveal`). Bounce only on momentum gestures. |
| Press scale 0.96 / scale-in 0.98 (Jakub) | Press `0.97`. Scale-in `0.95`–`0.97`. |
| Stagger 100 ms (Jakub) | `30`–`80` ms, rare first-run or success moments only. |
| Equal-height grids / hero metric (Impeccable) | Equal-height 2/3-col watch cards, the onboarding brand grid, and the Collection portfolio hero are intentional product surfaces. Avoid generic feature-card grids. |
| Emoji as UI icons (Impeccable) | Never use emoji as UI icons. Tap-to-react emoji in Messaging is user content and stays. |
| Expressive effects (`bolder` / `overdrive`) | Stay inside TimeBox's delight budget: first-run and celebratory moments such as the cold-start watch burst. Zero motion on high-frequency tabs. |

Attribution for adapted principles lives in `NOTICE.md`.


Gallery (decision 0098) is the current app-wide visual language and supersedes older typography, scan and detail-stage descriptions: warm paper / evening green canvas, Inter titles, watch names, reading and controls, and mono compact evidence. Decision 0099 limits Instrument Serif to the Collection total and paywall headlines/offer. Brand and model share one title with equal size, weight and color. Shared `GalleryWatchIdentity`, `GalleryWatchCaption` and `GalleryFactRow` own the hierarchy. Grids show a combined Brand + Model title on up to two lines. Watch Detail leads with identity above the watch on the shared canvas. Scan rationale/history move into disclosures; confirmation leads with `Make it yours.`, a 72 pt watch and compact optional purchase-price input. Saved leads with `A good addition.` and never presents a missing valuation as failure. The primary paywall uses three stacked plan rows and, for `scan_price`, the scanned watch. Closing that placement keeps Find the price and reveals a neutral filled Save to collection button beneath it; Save opens ownership details. Camera, green onboarding, rescue gift and share posters retain their purposeful specialized stages. See `DESIGN.md` for exact tokens.

Gallery accessibility: primary labels wrap instead of truncating; fact rows and paywall legal links stack. At accessibility text sizes, billing/legal content scrolls while the paywall CTA stays pinned. Redundant contextual headers are omitted; grid names use a unified Inter title; never apply all-caps styling. The chart rail displays `All`. At accessibility sizes, timeframe rails scroll and the empty Collection guide becomes a full-width Add button.


Shared buttons (decision 0100): full-width primary and secondary actions use 52 pt minimum height, continuous 16 pt corners and 16 pt Inter SemiBold in natural case. Primary is deep emerald `#006039` with white text. Secondary is borderless stone `#E8E6DF` / charcoal `#292C2A` with appearance-specific ink. Compact actions remain capsules with 44 pt hit targets, and text actions remain unfilled. Existing `HairlineGhost*` names supply the new neutral default; poster ink overrides, white onboarding actions and rescue treatments retain their context. Loading keeps full contrast, spinner plus readable copy, stable label space and disabled interaction. Saved shows an emerald `See my collection` above a neutral `Scan another`, separated by 12 pt. No simulated save delay is added.


Header restraint (decision 0101): lead with the actual title, watch identity or value. Do not add a small stage/category label above it. Scan omits Identification / Price estimate; confirmation omits Your collection and its generic subtitle; Saved omits Added to your collection; paywall omits TimeBox membership; Collection starts directly on its balance. The empty guide says only Add your first watch. Settings keeps grouped cards without Plan / Account / Sign in / Preferences headings. Retain field labels, metric captions where the amount would be ambiguous, sample/demo disclosures, camera progress and Tester controls. `GalleryEyebrow` and its typography token are removed. Preserve close-button clearance beside the scan identity, without an empty heading row.


Scan image completion (decision 0102): photo-scan results show identity immediately, but the primary action reads `Creating image…` and is disabled until the generated image has downloaded and decoded successfully. An exact bundled cutout is already ready. The gate covers both Find the price/paywall and Continue to ownership, including unlisted results; catalog/manual entry and onboarding samples retain their existing flow. Errors or polling timeouts show `Try image again`, never unlock progression, and keep Close available. Retry logs `scan_picture_retried`; `watch_picture_resolved` reports generation, timeout or download failures. Generation remains independent of payment. Legacy saved watches can still finish pending pictures in the background.


Scan continuity (decision 0103): use `ScanCapturedPhoto` for caseback thumbnail, inspection and pending artwork. Preserve its complete aspect-fit photograph and Reduce Motion fallback. Use real response state for inspection completion; do not restore the catalog reel, timed phases or synthetic observations. Camera framing feedback is distinct from identification. Imported crops must match exported pixels and remain cancellable before upload.


Inline watch fact (decision 0104): identification shows the available `funFact` directly beneath the unified watch name in centered 16 pt Inter body copy, secondary ink and natural case. It wraps fully with Dynamic Type, has no small heading, and disappears without a placeholder when empty. Identification omits the duplicate About this watch row; paid pricing keeps that disclosure beside its compact identity. The client displays the server-provided fact without another request; the server may use the bounded cached fallback in decision 0109. Image readiness and paid pricing gates remain unchanged. Existing scan presentation/disclosure events cover this presentation change.


Camera-first Add Watch (decision 0106): the framing guide stays centered on the full screen independently of the safe-area controls; the approved capture screen places the centered 72 pt shutter above one evenly spaced row: Link, Photos, Search, Add by hand. Secondary actions use bare 24 pt glyphs, Inter captions and at least 44 pt touch targets. The old source tray, promotional watch asset, library thumbnail and search tooltip are removed. Link opens its existing tray; returning from Link or Search restores the camera. Photos retains adjustment before front/caseback preparation. Add by hand opens the guided identity and ownership flow (decision 0107). The caseback keeps Photos and Retake front beneath its shutter. Camera-denied users retain all alternative sources, with capture disabled. At accessibility sizes the four source actions use two columns to preserve whole words, and the guidance scrolls in an 88 pt region above the frame while the capture controls remain reachable. Camera/gallery/manual/link/search selection emits `add_watch_source_selected`; the required pair, image-readiness and paid-pricing gates remain unchanged.

Tapping the centered framing guide toggles square corners and a circle, including the matching outside-frame shade. The choice stays through source navigation and front/caseback within the Add Watch session. Both shapes share the same centered bounds; imported/exported photos keep their rectangular crop and are never masked into a circle. The control exposes its Square/Circle value and toggle hint to VoiceOver, uses the shared morph spring for one animatable outline and matching shade, plus a selection haptic, and emits `scan_frame_changed` with shape and capture side.


Guided manual entry (decision 0107): Add by hand leads with its title and plain guidance, a compact optional personal-photo row, white label-in-box Brand and Model fields, optional Reference with caseback/papers guidance, and offline suggestions. Never require a catalog match. Suggestions stay editable and fill no price. The pinned Continue shows 1 of 2; ownership shows 2 of 2 and Save to collection. Edit watch details returns to identity without losing ownership inputs. Personal photo overrides catalog art; changed names/references drop the suggestion's artwork. Ownership retains the shared Gallery confirmation, condition controls stack at accessibility sizes, the decorative confirmation thumbnail drops out so long names use the full width, and the collector's valuation is a disclosed optional field. Closing a populated form offers Keep editing and Discard watch in a content-hugging custom card. Respect whole-word wrapping, the keyboard and pinned actions in both appearances.

The frame transition interpolates one corner path into a circle: corner radii grow while the side gaps close, with the outside shade using the same radius. Both use `AppTheme.Motion.morph` (0.38 response / 0.90 damping) and can reverse mid-transition. Reduce Motion switches shapes without geometric animation. `WatchInFrameTests` checks intermediate bounds and mask geometry.

After a manual save, `Add another by hand` opens a clean manual draft directly, retaining the watch already saved. Photo scans keep `Scan another`. The photo/amount manual journey also verifies this repeat-add path.


Approved scan experience (decision 0108): Read → Reveal → Find price → Price result → Ownership → Saved. Reading composes the real front/caseback pair with a restrained optical pass. Reveal keeps the complete watch and a wrapping story beneath the unified name. An explicit paid lookup opens `ScanPriceSearchView` while pending; no value or Save action appears there, and cached answers advance immediately. Cancel preserves the watch and offers retry or Continue without a price. A resolved estimate uses Continue; ownership details contain the final save confirmation. Saved respects value privacy and unknown amounts. Shared watch geometry and opaque studio illumination connect the pages; Reduce Motion removes spatial travel and decorative sweeps. Condition and Box/Papers stack at accessibility sizes, and scrolled content stays below the status bar. Curated server facts take priority over a bounded model story from the existing identification call; exact-model client facts cover older responses. No extra AI call. Identity/confidence validation discards mismatched stories. See `docs/decisions/0108-scan-atelier-and-model-stories.md`.

The shared scan/confirmation/saved studio light keeps an opaque Gallery canvas behind its radial highlight, so underlying Collection content never shows through.
