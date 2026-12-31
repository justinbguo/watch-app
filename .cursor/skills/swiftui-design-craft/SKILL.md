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

1. Read `DESIGN.md` and the always-applied design rule. Confirm the screen's locked chrome: Collection has no title, Profile has no `Your Profile` title, modals use `CustomPopupOverlay`, compact cards hug their content, Share Collection and the Add Watch camera HUD use the full-screen overlay, Collection filters use Editorial Rail, Wishlist tabs use Matte Chalk, primary buttons use flat emerald buttons, secondary buttons use Hairline Ghost, and every button icon stays bare.
2. Open the neighboring screen or shared primitive that already works. Reuse its tokens and components. A different preference is a poor reason to restyle a consistent surface.
3. Name the primary action, the states the screen can reach, and whether motion is feedback, continuity, or a rare delight moment.
4. If a source principle below conflicts with TimeBox, use the Resolved conflicts table. Do not "split the difference."

## Layout stability and spacing

- Keep neighboring views still when a label, count, or icon changes. Watch Cancel, trailing values, and adjacent pills while a control updates.
- Reserve fixed slots for loading and updating labels. Stack idle and pending copy in one grid cell, or give the slot a minimum width from the longest expected string.
- Changing numbers use JetBrains Mono tabular digits. Reserve the widest expected format when a count can gain a digit (`9` to `10`, `$999` to `$1,000`).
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
- Disabled and loading controls do not press-scale into a false affordance. They drop to the shipped disabled opacity.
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
| SF Pro / semantic system colors (Impeccable iOS) | Inter + JetBrains Mono (numbers and refs only), Instrument Serif Regular on the paywall headline and Collection total, and `AppTheme` adaptive tokens. |
| 1 px resting border/shadow ring and input borders (Jakub) | Zero resting card borders. `tactileCard` / `tactileOption` use surface contrast, a bottom lip, and a soft shadow. Inputs use white-with-shadow `watchInputField()`. Hairline Ghost secondary buttons may use a 1 pt ink stroke. |
| Icon wells / circular icon badges on labeled buttons | Bare SF Symbol beside the label on every button. No circular well around the glyph. |
| 1 px image outlines (Jakub) | Never outline transparent watch PNG cutouts. |
| Bounce 0.1–0.3 / 100–160 ms press / CSS curves (Emil) | Shipped `AppTheme.Motion` springs (`snappy` / `morph` / `reveal`). Bounce only on momentum gestures. |
| Press scale 0.96 / scale-in 0.98 (Jakub) | Press `0.97`. Scale-in `0.95`–`0.97`. |
| Stagger 100 ms (Jakub) | `30`–`80` ms, rare first-run or success moments only. |
| Equal-height grids / hero metric (Impeccable) | Equal-height 2/3-col watch cards, the onboarding brand grid, and the Collection portfolio hero are intentional product surfaces. Avoid generic feature-card grids. |
| Emoji as UI icons (Impeccable) | Never use emoji as UI icons. Tap-to-react emoji in Messaging is user content and stays. |
| Expressive effects (`bolder` / `overdrive`) | Stay inside TimeBox's delight budget: first-run and celebratory moments such as the cold-start watch burst. Zero motion on high-frequency tabs. |

Attribution for adapted principles lives in `NOTICE.md`.
